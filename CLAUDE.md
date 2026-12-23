# insurance-form-tool

客戶端（GitHub Pages，純靜態 HTML/JS，無後端）PDF 表單預填工具。讓使用者在網頁表單填入客戶資料一次，自動套入多份中文保險/信託文件範本的對應欄位，產生可下載、文字可選取/可搜尋的真實向量文字 PDF（非截圖）。

- Live: https://kensbase.github.io/insurance-form-tool/
- 所有與使用者的溝通一律使用繁體中文。
- 每次改動都要把頁尾「版本 vX.Y.Z」往上跳一版，commit message 用中文簡述改了什麼，push 後回報使用者時固定格式：網址一行、「版本 vX.Y.Z」下一行。

## 檔案結構

專案有兩個互相獨立的頁面：

- `index.html`（約16-17MB）：保單表格填寫工具，行政使用，以下章節除非特別註明都在講這個檔案
- `customer.html`（約30KB）：客戶資料表，業務在手機上填寫，完成後以 PDF 檔經系統分享選單（`navigator.share`，需 HTTPS）傳到 LINE／Gmail 或下載，行政再用 `index.html` 的「匯入資料」讀入。沒有投保商品名稱欄位，PDF 內附的 CSV 也刻意不輸出該列。有自己的頁尾版本號
  - 分享與下載都是 PDF：把輸入資料排成一頁 A4 表格（`PDF_TABLES` 定義版面，內容過長會整張縮小），pdf-lib／fontkit 與字型在開始填寫時於背景載入，打開核對畫面就先產生 PDF（`navigator.share` 必須緊接在點擊之後，不能按了才產生）；字型缺的人名用字改用裝置字型畫成小圖。PDF 內附可匯入的 CSV（附件 `customer-data.csv`），`index.html` 的「匯入資料」可直接讀 CSV 或這份 PDF
  - 視覺沿用安創官網（象牙白 `#FBF8F2`、深海軍藍 `#16264A`、香檳金 `#B08D57`；卡片圓角 12px、欄位與按鈕 6px），PDF 也用同一套。`assets/antrend-logo.png`（頁首與 PDF）、`assets/antrend-mark.png`（分頁圖示）由官網 SVG 轉出，Logo 不可改色或變形
  - 正式網址 https://customer.antrendhwg.com ，用 `bash deploy-customer.sh` 部署（Cloudflare Workers 靜態網站 `antrend-customer`，只上傳 `customer.html` 與它用到的字型、Logo，不含 `index.html`）。push 到 GitHub 不會更新這個網址，改了 `customer.html` 要另外跑腳本；新增它引用的檔案時，腳本的 `build()` 也要加。GitHub Pages 的舊網址仍保留。不要在專案根目錄直接跑 wrangler，它會自動產生設定並試圖上傳整個專案
- `fonts/NotoSansTC-Regular.ttf`：`customer.html` 的 PDF 字型，內容同 `FONT_BASE64`，但字形已用 fontTools 重新對齊為 4 bytes（`glyf.padding = 4`）。未對齊時 `embedFont(..., {subset: true})` 產生的 PDF 會大量缺字，更換字型時必須再做一次

沒有建置流程、沒有 npm/webpack，就是一個可以直接雙擊打開或丟上 GitHub Pages 的靜態檔案。

`index.html` 很大是因為內嵌了 base64 編碼的字型與多份 PDF 範本當作 JS 常數：

- `FONT_BASE64`：合併過的 CJK 字型（給 pdf-lib 用於繪製中文字）
- `PDF_BASE64`：信託投保表格（10頁）
- `CTF_PDF_BASE64`：周大福投保書（202609版，34頁）＝ 財務需要分析表 FNA（p0-9）＋ 投保申請書（p10-31）＋ 重要資料聲明書—轉保（p32-33，填中文姓名）；原版的封面、空白頁及其餘附件已刪除（頁碼皆為 0-indexed）。舊版的「周大福財務報告」(`FIN_PDF_BASE64`) 已併入此檔
- `SUPP_PDF_BASE64`：周大福補充說明
- `DINGXIN_PDF_BASE64`：鼎欣服務合約及財務分析表（17頁）

**重要**：因為有這些超長單行 base64 常數，不要對整個檔案做 `cat`/`grep -n` 這類會印出整行內容的操作，容易一次爆幾百萬字元的 context。改用：
- 搜尋字串位置：用 Python `str.find()` 或精確範圍的 `grep -o`（只印匹配片段，不是整行）
- 讀取/修改某個常數：用 Python 定位 `const XXX_BASE64 = "` 開頭到下一個 `";` 結尾，再做字串替換
- 讀程式碼邏輯：用 Python 以函式名稱 + 大括號計數抓出精確範圍，或用 `grep -n` 但先確認該行不是 base64 行

## 技術棧

- `pdf.js`：預覽時把 PDF 頁面渲染成 canvas
- `pdf-lib` + `@pdf-lib/fontkit`：產生真正的向量文字 PDF（可以 `copyPages`/`insertPage`/`removePage` 來替換範本中的某幾頁）
- 三者都用 CDN `<script>` 標籤載入（cdnjs / jsdelivr），不走 npm

## FIELD_MAP 座標慣例

每份文件各自有一個 FIELD_MAP 陣列，條目格式：

```js
{page: 0, x: 193.4, bottom: 203.2, field: 'chineseName', wx0:180, wx1:292, wtop:189, wbottom:205}
```

- `page`：0-indexed 頁碼
- `x` = PyMuPDF `bbox.x0`，`bottom` = PyMuPDF `bbox.y1`（PyMuPDF 是 top-down 座標系，y 往下增加）
- 實際畫到 pdf-lib（bottom-up 座標系）時會轉換：`y = pageHeight - bottom`
- `wx0/wx1/wtop/wbottom`：該欄位的「框格」範圍，部分舊欄位可能沒有這組，非必要

### 常用的選用屬性

- `size`：字體大小覆寫（預設 `FONT_PT = 11`）
- `wrap: true` + `maxWidth` + `lineHeight`：多行自動換行（用在受益人姓名這類可能較長的欄位）
- `wipe: {x0,y0,x1,y1}`：畫文字前先在這個矩形範圍畫白色矩形蓋掉。用途：有些「空白」範本其實殘留了舊的藍色佔位文字（範本製作時沒清乾淨），需要先蓋白再寫入，避免文字重疊
- `align: 'center'`：把 `x` 當作文字中心點（用在簽名底線下方要置中的姓名）
- `align: 'right'`：把 `x` 當作文字右端對齊點（用 `font.widthOfTextAtSize` 反推起筆位置），用在數字要緊貼在固定文字標籤前面的情況（例如日期格式「27日」要讓「27」緊貼在「日」字前）

## Checkbox / 勾選機制

原始範本裡「已勾選」的呈現方式是一個藍色（0,0,1）純外框方塊，疊在空方塊上面偏移一點。本工具改成畫一個藍色「✓」勾勾（兩條線段），並往左下微調（dx=-1.3, dy=+1.3）避免壓到表格框線。

對於範本裡「已有預設勾選」的 checkbox（例如男/女預設勾男），流程是：
1. `erase`：畫一個涵蓋「空格+舊藍色方塊」聯集範圍（留一點 padding）的白色矩形蓋掉
2. `restoreBox`（`drawEmptyBox`）：重新畫一個乾淨的黑色外框空格
3. `check`（`drawCheckTick`）：如果該選項應該被勾選，畫上藍色✓

對於範本裡本來就沒有預設勾選的 checkbox，只需要 `check` 這一步，`erase`/`restoreBox` 可省略。

身分證字號可以自動判斷性別：`detectGenderFromId(idNumber)` 去掉開頭英文字母後看第一位數字，1=男、2=女、其他=不勾選。

## 替換範本中的某幾頁

當使用者提供「某幾頁更新了」的新版空白 PDF，流程是用 pdf-lib（或 Node 裡的 PyMuPDF/fitz 做前置比對）：

```js
const [copiedPage] = await targetDoc.copyPages(sourceDoc, [0]);
targetDoc.insertPage(index, copiedPage);
targetDoc.removePage(oldIndex);
```

**在替換前一定要先比對新舊範本的文字版面**（見下方方法），因為新版面常常會重新排版、改變行距，導致原本校準好的 FIELD_MAP 座標偏移，需要重新計算，不能只换頁不查座標。

## 找欄位位置 / 比對新舊範本的方法（藍字比對法）

本專案的填入文字一律用深藍色 `rgb(0.102, 0.102, 0.549)`。要在一份新範本裡找出「這份文件原本預期要填哪些欄位」，或者比對新舊版面是否跑位，用 Python + PyMuPDF（`fitz`）：

```python
import fitz
doc = fitz.open('template.pdf')
d = doc[page_idx].get_text("dict")
for block in d["blocks"]:
    for line in block.get("lines", []):
        for span in line["spans"]:
            r = (span["color"] >> 16) & 255
            g = (span["color"] >> 8) & 255
            b = span["color"] & 255
            is_blue = b > 100 and b > r + 30
            # span["bbox"] = (x0, y0, x1, y1)，y0=上緣、y1=下緣（top-down）
```

比對新舊版面是否偏移的做法：把舊範本與新範本對應頁面的所有 text span（位置+文字）取出來做集合差集（`set` 相減），找出只在舊版或只在新版出現的片段。如果某個標籤文字（例如「Name of Grantor:」）的 y 座標整段差了一個固定值，代表那附近的欄位也要套用同樣的偏移量——用「新標籤座標 + (舊欄位座標 − 舊標籤座標)」反推新欄位座標，而不是用猜的。

**已知的陷阱**：有時某個位置明明是要填的欄位，但「空白」範本裡那個位置碰巧已經是藍色（範本製作時沒清乾淨），這種情況不會在 diff 裡被標成「新增」，要用人工判斷（對照同一份文件裡結構相同的其他位置）再決定要不要用 `wipe` 處理。

## 驗證流程

改動 FIELD_MAP 或範本後，正式寫回 `index.html` 前後都建議：

1. 從 `index.html` 裡精確抓出 `fillPdfFor`、相關 FIELD_MAP、以及字型/PDF 範本，組成一個獨立的 Node.js 測試腳本（用真正的 `pdf-lib`/`fontkit`，不是模擬），餵入測試資料產生 PDF。
2. 用 PyMuPDF 把產生的 PDF 特定區域裁切成 PNG（鎖定要檢查的欄位周圍），實際用 Read／看圖確認文字落在正確框格內、沒有與框線或既有文字重疊。
3. 對 `<script>` 裡的 JS 內容跑 `node --check` 做語法檢查（整份 `index.html` 是一個大檔案，直接檢查可避免手改內嵌 script 時漏打括號之類的低級錯誤）。
4. 確認無誤後才 bump 版本號、commit、push，並用 `web_fetch` 連帶 cache-busting query string 驗證 GitHub Pages 是否已經部署新版本（GitHub Pages 有快取，剛 push 完有時需要等數十秒）。

## 其他慣例

- 使用者給的新資料/需求如果涉及要「新增一份文件類型」，遵循既有模式：新增一個 `XXX_PDF_BASE64` + `XXX_FIELD_MAP`，在表單區塊加對應的欄位/按鈕，`generateAllDocuments()`（下載全部 PDF）裡也要記得補上新文件的 `checkboxes:` 選項（之前漏加過，是個真實踩過的坑）。下載全部會用 `fillMergedPdf()` 合併成單一 PDF（字型只嵌入一次），順序：投保書（依「選擇投保商品」）→ 周大福補充說明（僅周大福）→ 鼎欣 → 信託投保表格。
- 「匯出輸入資料」按鈕輸出一頁 PDF（`exportDataPdf()`、`DATA_PDF_TABLES`），版面由 `customer.html` 移植，改版面時兩邊要一起改；`exportCsv()` 只留給 Telegram 小幫手呼叫，不要刪。
- CSV 匯入/匯出功能（`CSV_LABEL_TO_ID`、`buildCsvText()`、`DATA_PDF_TABLES`）新增欄位時要同步更新；`customer.html` 的表單、`GROUPS`（CSV 標籤須與 `CSV_LABEL_TO_ID` 完全一致）與 `PDF_TABLES` 也要一起改。
- 進入密碼（v1.18.0 起，只有 `index.html`）：`<html class="locked">` 時只顯示 `#gate`，程式在 `<body>` 最前面。通過後把雜湊存進 localStorage `insuranceFormToolGate`，同一瀏覽器不用再輸入；換密碼後舊紀錄自動失效。repo 是公開的，**明文密碼不可寫進任何檔案或 commit**，要換密碼就請使用者提供，用新的隨機 salt 重算 `SALT`／`HASH`（PBKDF2-SHA256，`ITERATIONS` 次）。這只是擋一般訪客的門檻：頁面內容沒有加密，懂技術的人仍能從原始碼看到。
- 響應式版面：手機直向維持原本單欄設計；`@media (min-width:560px) and (orientation:landscape)` 起才套用橫向/桌面版面（兩層：560px 起側邊欄化、900px 起表單雙欄化）。用 `orientation:landscape` 而非單純寬度門檻，是因為 iPhone 橫向寬度依機型只有568~932px，單純用 `min-width:900px` 會漏掉大多數 iPhone。

## 目前進度
開新對話時先依照下列進度接續工作：
@進度.md
