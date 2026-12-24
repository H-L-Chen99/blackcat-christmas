/**
 * 黑貓貓的聖誕雪橇 — Google Sheets 雲端資料庫 API (Google Apps Script)
 *
 * 使用方式：
 * 1. 新建一個 Google 試算表 (Google Sheets)
 * 2. 點選上方選單「擴充功能」→「Apps Script」
 * 3. 將此檔案內容完整貼上取代原本程式碼，按 Ctrl+S 儲存
 * 4. 點選右上角「部署」→「新增部署作業」→ 類型選「網頁應用程式」
 *    - 執行身分：我
 *    - 誰可以存取：所有人
 * 5. 複製產生的「網頁應用程式網址 (https://script.google.com/macros/s/.../exec)」
 * 6. 貼到遊戲登入畫面的「☁️ 試算表設定」或 scripts/game_data.gd 的 DEFAULT_GAS_URL 即可！
 */

function getOrCreateSheets_() {
  var ss = SpreadsheetApp.getActiveSpreadsheet();

  var accSheet = ss.getSheetByName('Accounts');
  if (!accSheet) {
    accSheet = ss.insertSheet('Accounts');
    accSheet.appendRow(['id', 'name', 'coins', 'best_score', 'owned_json', 'equipped_json', 'updated_at']);
    // 預先建立 00 ~ 11 共 12 個聚會帳號（初始 10,000 金幣）
    var defaultOwned = JSON.stringify(['sleigh_red', 'none']);
    var defaultEquipped = JSON.stringify({
      sleigh_color: 'sleigh_red',
      sleigh_rear: 'none',
      sleigh_front: 'none',
      hat: 'none',
      neck: 'none',
      companion: 'none'
    });
    var partyNames = [
      '蟹肉包', '西瓜', '滷蛋的室友', 'R',
      '長榮大學-J', '薯條加大', '嫂子', 'C寶',
      '阿龍 ㄉㄨㄚˋ欸', '木2.0', 'ban我啊', '可愛の黑貓貓'
    ];
    var now = new Date().toISOString();
    for (var i = 0; i < 12; i++) {
      var idStr = (i < 10 ? '0' : '') + i;
      accSheet.appendRow([idStr, partyNames[i], 10000, 0, defaultOwned, defaultEquipped, now]);
    }
    // 內建管理員帳號 999（給予 99,999 金幣方便測試全部裝扮，不計入正式名次）
    accSheet.appendRow(['999', '管理員', 99999, 0, defaultOwned, defaultEquipped, now]);
  }

  var lbSheet = ss.getSheetByName('Leaderboard');
  if (!lbSheet) {
    lbSheet = ss.insertSheet('Leaderboard');
    lbSheet.appendRow(['timestamp', 'account_id', 'account_name', 'score', 'equipped_json']);
  }

  return { accSheet: accSheet, lbSheet: lbSheet };
}

function jsonResponse_(obj) {
  return ContentService
    .createTextOutput(JSON.stringify(obj))
    .setMimeType(ContentService.MimeType.JSON);
}

function doGet(e) {
  try {
    var sheets = getOrCreateSheets_();
    var accValues = sheets.accSheet.getDataRange().getValues();
    var accounts = [];
    for (var i = 1; i < accValues.length; i++) {
      var row = accValues[i];
      if (!row[0] && row[0] !== 0) continue;
      var idStr = String(row[0]);
      if (idStr.length === 1) idStr = '0' + idStr;
      accounts.push({
        id: idStr,
        name: String(row[1] || ('玩家 ' + idStr)),
        coins: Number(row[2] || 0),
        best_score: Number(row[3] || 0),
        owned: JSON.parse(row[4] || '["sleigh_red","none"]'),
        equipped: JSON.parse(row[5] || '{}')
      });
    }

    var lbValues = sheets.lbSheet.getDataRange().getValues();
    var leaderboard = [];
    for (var j = 1; j < lbValues.length; j++) {
      var r = lbValues[j];
      if (!r[1] && r[1] !== 0) continue;
      leaderboard.push({
        timestamp: String(r[0] || ''),
        account_id: String(r[1]),
        account_name: String(r[2] || ''),
        score: Number(r[3] || 0),
        equipped: JSON.parse(r[4] || '{}')
      });
    }
    leaderboard.sort(function(a, b) { return b.score - a.score; });

    return jsonResponse_({ ok: true, accounts: accounts, leaderboard: leaderboard.slice(0, 100) });
  } catch (err) {
    return jsonResponse_({ ok: false, error: String(err) });
  }
}

function doPost(e) {
  var lock = LockService.getScriptLock();
  lock.waitLock(10000);
  try {
    var data = JSON.parse(e.postData.contents);
    var sheets = getOrCreateSheets_();
    var now = new Date().toISOString();

    if (data.action === 'upsert_account' && data.account) {
      var acc = data.account;
      var idStr = String(acc.id);
      var rows = sheets.accSheet.getDataRange().getValues();
      var foundRow = -1;
      for (var i = 1; i < rows.length; i++) {
        var existingId = String(rows[i][0]);
        if (existingId.length === 1) existingId = '0' + existingId;
        if (existingId === idStr) {
          foundRow = i + 1;
          break;
        }
      }
      var rowData = [
        idStr,
        String(acc.name || ('玩家 ' + idStr)),
        Number(acc.coins || 0),
        Number(acc.best_score || 0),
        JSON.stringify(acc.owned || ['sleigh_red', 'none']),
        JSON.stringify(acc.equipped || {}),
        now
      ];
      if (foundRow > 0) {
        sheets.accSheet.getRange(foundRow, 1, 1, 7).setValues([rowData]);
      } else {
        sheets.accSheet.appendRow(rowData);
      }
      return jsonResponse_({ ok: true });
    }

    if (data.action === 'add_score' && data.entry) {
      var en = data.entry;
      sheets.lbSheet.appendRow([
        en.timestamp || now,
        String(en.account_id || '00'),
        String(en.account_name || ''),
        Number(en.score || 0),
        JSON.stringify(en.equipped || {})
      ]);
      return jsonResponse_({ ok: true });
    }

    return jsonResponse_({ ok: false, error: 'Unknown action' });
  } catch (err) {
    return jsonResponse_({ ok: false, error: String(err) });
  } finally {
    lock.releaseLock();
  }
}
