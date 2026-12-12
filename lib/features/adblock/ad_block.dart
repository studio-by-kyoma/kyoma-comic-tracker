import 'package:flutter_inappwebview/flutter_inappwebview.dart';

/// Aturan ad-block. Tiga lapis:
/// 1. [contentBlockers] — blokir request ke domain jaringan iklan umum.
/// 2. [hideCss] — sembunyikan kotak iklan standar + balikin scroll yang dikunci.
/// 3. [cleanupJs] — (a) buang banner afiliasi (gambar yang nge-link ke situs
///    lain, termasuk banner judi yang di-host situs komiknya sendiri) dan
///    (b) tutup popup "anti-adblock" + buka scroll yang dikunci popup.
///    Dijalankan berulang via MutationObserver karena banner/popup sering
///    disuntik belakangan.
class AdBlock {
  const AdBlock._();

  static const List<String> _adDomains = [
    'doubleclick.net',
    'googlesyndication.com',
    'googleadservices.com',
    'adservice.google.com',
    'adnxs.com',
    'pubmatic.com',
    'rubiconproject.com',
    'criteo.com',
    'criteo.net',
    'taboola.com',
    'outbrain.com',
    'propellerads.com',
    'propu.sh',
    'popads.net',
    'popcash.net',
    'adsterra.com',
    'hilltopads.net',
    'exoclick.com',
    'juicyads.com',
    'mgid.com',
    'revcontent.com',
    'media.net',
    'onclickads.net',
    'adskeeper.com',
    'clickadu.com',
    'bidvertiser.com',
    'adcash.com',
    'monetag.com',
    'highperformanceformat.com',
    'profitabledisplaynetwork.com',
  ];

  static List<ContentBlocker> get contentBlockers => [
        for (final d in _adDomains)
          ContentBlocker(
            trigger: ContentBlockerTrigger(urlFilter: '.*${_escape(d)}.*'),
            action:
                ContentBlockerAction(type: ContentBlockerActionType.BLOCK),
          ),
      ];

  static const String hideCss = '''
    ins.adsbygoogle,
    iframe[src*="ads"],
    iframe[src*="doubleclick"],
    iframe[src*="googlesyndication"],
    .ads, .iklan, .advertisement,
    [id^="ad-"], [class^="ad-"],
    [id*="banner"], [class*="banner"] {
      display: none !important;
    }
    html, body {
      overflow: auto !important;
      height: auto !important;
      position: static !important;
    }
  ''';

  /// Pembersih gabungan: banner afiliasi + popup anti-adblock.
  static const String cleanupJs = r'''
(function(){
  if (window.__ctClean) return; window.__ctClean = true;
  function host(u){ try { return new URL(u, location.href).hostname.replace(/^www\./,''); } catch(e){ return ''; } }
  var here = location.hostname.replace(/^www\./,'');

  function killBanners(){
    try {
      var links = document.querySelectorAll('a[href]');
      for (var i=0;i<links.length;i++){
        var a = links[i];
        var h = host(a.href);
        if (h && h !== here && a.querySelector('img')) {
          a.style.setProperty('display','none','important');
          var p = a.parentElement;
          if (p && p.children.length === 1) p.style.setProperty('display','none','important');
        }
      }
    } catch(e){}
  }

  function killNag(){
    try {
      var vw = window.innerWidth, vh = window.innerHeight;
      var all = document.body ? document.body.querySelectorAll('*') : [];
      for (var i=0;i<all.length;i++){
        var el = all[i];
        var cs = window.getComputedStyle(el);
        if (cs.display === 'none') continue;
        if (cs.position === 'fixed' || cs.position === 'absolute') {
          var r = el.getBoundingClientRect();
          var big = r.width >= vw*0.7 && r.height >= vh*0.5;
          var z = parseInt(cs.zIndex, 10) || 0;
          if (big && z >= 100) {
            el.style.setProperty('display','none','important');
          }
        }
      }
      // Buka scroll yang sering dikunci popup.
      document.documentElement.style.setProperty('overflow','auto','important');
      if (document.body){
        document.body.style.setProperty('overflow','auto','important');
        document.body.style.setProperty('position','static','important');
        ['modal-open','no-scroll','stop-scrolling','overflow-hidden','noscroll']
          .forEach(function(c){ document.body.classList.remove(c); });
      }
    } catch(e){}
  }

  function sweep(){ killBanners(); killNag(); }

  sweep();
  [600, 1500, 3000, 5000].forEach(function(t){ setTimeout(sweep, t); });

  try {
    var pending = false;
    var mo = new MutationObserver(function(){
      if (pending) return;
      pending = true;
      setTimeout(function(){ pending = false; sweep(); }, 400);
    });
    mo.observe(document.documentElement, { childList:true, subtree:true });
  } catch(e){}
})();
''';

  static String _escape(String domain) => domain.replaceAll('.', r'\.');
}
