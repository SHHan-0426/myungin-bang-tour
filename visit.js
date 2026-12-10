/* 방문(접속) 기록 — Supabase mb_visits 에 1줄 insert.
   개인정보 없음: 브라우저 임의 ID + 경로 + 유입 호스트명만.
   같은 경로는 30분에 한 번만 기록(새로고침 과다 집계 방지). */
(function () {
  var URL = 'https://dmxotyhlbbvqntyqkzlc.supabase.co';
  var KEY = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImRteG90eWhsYmJ2cW50eXFremxjIiwicm9sZSI6ImFub24iLCJpYXQiOjE3Nzg5MjExMDMsImV4cCI6MjA5NDQ5NzEwM30.qBmKjw4UGrcohgf40cVdrtnOdctEkty8ZNhHCq97E_Y';

  try {
    function rid() {
      return Date.now().toString(36) + Math.random().toString(36).slice(2, 10);
    }
    var vid = localStorage.getItem('mb_vid');
    if (!vid) { vid = rid(); localStorage.setItem('mb_vid', vid); }
    var sid = sessionStorage.getItem('mb_sid');
    if (!sid) { sid = rid(); sessionStorage.setItem('mb_sid', sid); }

    var path = location.pathname
      .replace(/\/index\.html$/, '/')
      .replace(/\.html$/, '');
    if (!path) path = '/';

    // 같은 경로 30분 쓰로틀
    var tk = 'mb_v_' + path;
    var last = +(localStorage.getItem(tk) || 0);
    var now = Date.now();
    if (now - last < 30 * 60 * 1000) return;
    localStorage.setItem(tk, String(now));

    var ref = '';
    try {
      if (document.referrer) {
        var h = new URL(document.referrer).hostname;
        if (h && h !== location.hostname) ref = h;
      }
    } catch (e) {}

    fetch(URL + '/rest/v1/mb_visits', {
      method: 'POST',
      headers: {
        'apikey': KEY,
        'Authorization': 'Bearer ' + KEY,
        'Content-Type': 'application/json',
        'Prefer': 'return=minimal'
      },
      body: JSON.stringify({ path: path, visitor: vid, session: sid, ref: ref }),
      keepalive: true
    }).catch(function () {});
  } catch (e) { /* 기록 실패는 조용히 무시 */ }
})();
