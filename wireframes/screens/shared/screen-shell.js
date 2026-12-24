// Shared Screen Shell Logic for HostelGrid Modular Wireframes
document.addEventListener('DOMContentLoaded', function() {
  var timeEl = document.querySelector('.status-time');
  if (timeEl) {
    var updateTime = function() {
      var now = new Date();
      var h = String(now.getHours()).padStart(2, '0');
      var m = String(now.getMinutes()).padStart(2, '0');
      timeEl.textContent = h + ':' + m;
    };
    updateTime();
    setInterval(updateTime, 30000);
  }

  var navMap = {
    'nav-dashboard': '03_dashboard.html',
    'nav-matrix': '04_bed_matrix.html',
    'nav-dues': '06_dues_collections.html',
    'nav-incidents': '09_incidents_diary.html',
    'nav-settings': '11_settings_hub.html'
  };

  for (var id in navMap) {
    (function(targetId, targetUrl) {
      var btn = document.getElementById(targetId);
      if (btn) {
        btn.addEventListener('click', function(e) {
          e.preventDefault();
          window.location.href = targetUrl;
        });
      }
    })(id, navMap[id]);
  }
});
