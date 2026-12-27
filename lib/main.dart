import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Color(0xFF0A0C12),
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Color(0xFF161C28),
  ));
  runApp(const BloodBrowserApp());
}

class BloodBrowserApp extends StatelessWidget {
  const BloodBrowserApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Blood Browser',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0A0C12),
        primaryColor: const Color(0xFF6E50FF),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF6E50FF),
          surface: Color(0xFF161C28),
        ),
        useMaterial3: true,
      ),
      home: const BrowserHome(),
    );
  }
}

class BrowserTab {
  final WebViewController controller;
  String title;
  String url;
  bool isPrivate;
  bool isDesktop;

  BrowserTab({
    required this.controller,
    this.title = 'New Tab',
    this.url = '',
    this.isPrivate = false,
    this.isDesktop = false,
  });
}

class BrowserHome extends StatefulWidget {
  const BrowserHome({super.key});

  @override
  State<BrowserHome> createState() => _BrowserHomeState();
}

class _BrowserHomeState extends State<BrowserHome> {
  final List<BrowserTab> _tabs = [];
  int _activeIndex = 0;
  bool _isPrivate = false;
  bool _desktopMode = false;
  double _progress = 0;
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _findController = TextEditingController();
  bool _showFindBar = false;
  String _homepage = 'https://www.google.com';
  String _searchEngine = 'google';

  // Colors matching Android version
  static const _bg = Color(0xFF0A0C12);
  static const _panel = Color(0xFF161C28);
  static const _panel2 = Color(0xFF1E2636);
  static const _text = Color(0xFFF0F4FA);
  static const _muted = Color(0xFF8C98AC);
  static const _accent = Color(0xFF6E50FF);
  static const _private = Color(0xFFB43C8C);

  @override
  void initState() {
    super.initState();
    _loadPrefs().then((_) => _addTab(_homepage, private: _isPrivate));
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _homepage = prefs.getString('homepage') ?? 'https://www.google.com';
      _searchEngine = prefs.getString('search_engine') ?? 'google';
    });
  }

  Future<void> _savePrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('homepage', _homepage);
    await prefs.setString('search_engine', _searchEngine);
  }

  WebViewController _createController({bool private = false, bool desktop = false}) {
    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(_bg)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (progress) {
            if (mounted) setState(() => _progress = progress / 100);
          },
          onPageStarted: (url) {
            if (mounted) {
              setState(() {
                _addressController.text = url;
                _progress = 0.05;
              });
            }
          },
          onPageFinished: (url) async {
            if (!mounted) return;
            final title = await _tabs[_activeIndex].controller.getTitle();
            setState(() {
              _tabs[_activeIndex].url = url;
              _tabs[_activeIndex].title = title ?? 'Page';
              _addressController.text = url;
              _progress = 0;
            });
            if (!private) _saveHistory(url, title ?? 'Page');
          },
          onWebResourceError: (error) {
            // ignore for now
          },
        ),
      );

    if (desktop) {
      controller.setUserAgent(
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
      );
    }

    return controller;
  }

  void _addTab(String url, {bool private = false}) {
    final controller = _createController(private: private, desktop: _desktopMode);
    final tab = BrowserTab(
      controller: controller,
      isPrivate: private,
      isDesktop: _desktopMode,
      url: url,
    );
    setState(() {
      _tabs.add(tab);
      _activeIndex = _tabs.length - 1;
      _isPrivate = private;
    });
    controller.loadRequest(Uri.parse(_resolveUrl(url)));
  }

  String _resolveUrl(String input) {
    final raw = input.trim();
    if (raw.isEmpty) return _homepage;

    if (raw.startsWith('http://') || raw.startsWith('https://')) {
      return raw;
    }

    // Simple domain check
    final domainRegex = RegExp(
      r'^(?:localhost|(?:[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.)+[a-z]{2,}|(?:\d{1,3}\.){3}\d{1,3})(?::\d{1,5})?(?:[/?#].*)?$',
      caseSensitive: false,
    );

    if (domainRegex.hasMatch(raw)) {
      return 'https://$raw';
    }

    final encoded = Uri.encodeComponent(raw);
    switch (_searchEngine) {
      case 'duckduckgo':
        return 'https://duckduckgo.com/?q=$encoded';
      case 'bing':
        return 'https://www.bing.com/search?q=$encoded';
      case 'yahoo':
        return 'https://search.yahoo.com/search?p=$encoded';
      default:
        return 'https://www.google.com/search?q=$encoded';
    }
  }

  void _navigate() {
    final url = _resolveUrl(_addressController.text);
    _tabs[_activeIndex].controller.loadRequest(Uri.parse(url));
  }

  Future<void> _saveHistory(String url, String title) async {
    if (_isPrivate || url.startsWith('about:')) return;
    final prefs = await SharedPreferences.getInstance();
    final old = prefs.getStringList('history') ?? [];
    final entry = '$title|$url';
    old.removeWhere((e) => e.endsWith('|$url'));
    old.insert(0, entry);
    if (old.length > 300) old.removeRange(300, old.length);
    await prefs.setStringList('history', old);
  }

  Future<void> _saveBookmark(String url, String title) async {
    if (_isPrivate) {
      _toast('Bookmarks disabled in private mode');
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final old = prefs.getStringList('bookmarks') ?? [];
    if (old.any((e) => e.endsWith('|$url'))) {
      _toast('Already bookmarked');
      return;
    }
    old.insert(0, '$title|$url');
    await prefs.setStringList('bookmarks', old);
    _toast('Bookmark saved');
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(seconds: 2)),
    );
  }

  void _closeCurrentTab() {
    if (_tabs.length == 1) {
      _tabs[0].controller.loadRequest(Uri.parse('about:blank'));
      setState(() {
        _tabs[0].title = 'New Tab';
        _addressController.clear();
      });
      return;
    }
    setState(() {
      _tabs.removeAt(_activeIndex);
      _activeIndex = _activeIndex.clamp(0, _tabs.length - 1);
      _isPrivate = _tabs[_activeIndex].isPrivate;
      _desktopMode = _tabs[_activeIndex].isDesktop;
      _addressController.text = _tabs[_activeIndex].url;
    });
  }

  void _showTabSwitcher() {
    showModalBottomSheet(
      context: context,
      backgroundColor: _panel,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Tabs (${_tabs.length})',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _text),
                ),
              ),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: _tabs.length,
                  itemBuilder: (_, i) {
                    final t = _tabs[i];
                    return ListTile(
                      leading: Icon(
                        t.isPrivate ? Icons.lock : Icons.public,
                        color: t.isPrivate ? _private : _accent,
                      ),
                      title: Text(
                        t.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: i == _activeIndex ? _accent : _text,
                          fontWeight: i == _activeIndex ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                      subtitle: Text(
                        t.url,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: _muted, fontSize: 12),
                      ),
                      trailing: i == _activeIndex
                          ? const Icon(Icons.check_circle, color: _accent)
                          : null,
                      onTap: () {
                        setState(() {
                          _activeIndex = i;
                          _isPrivate = t.isPrivate;
                          _desktopMode = t.isDesktop;
                          _addressController.text = t.url;
                        });
                        Navigator.pop(ctx);
                      },
                    );
                  },
                ),
              ),
              const Divider(color: _panel2),
              ListTile(
                leading: const Icon(Icons.add, color: _accent),
                title: const Text('New Tab', style: TextStyle(color: _text)),
                onTap: () {
                  Navigator.pop(ctx);
                  _addTab(_homepage, private: _isPrivate);
                },
              ),
              ListTile(
                leading: const Icon(Icons.close, color: Colors.redAccent),
                title: const Text('Close current tab', style: TextStyle(color: _text)),
                onTap: () {
                  Navigator.pop(ctx);
                  _closeCurrentTab();
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  void _showMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: _panel,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.tab, color: _text),
                title: Text('Tabs (${_tabs.length})', style: const TextStyle(color: _text)),
                onTap: () {
                  Navigator.pop(ctx);
                  _showTabSwitcher();
                },
              ),
              ListTile(
                leading: Icon(_isPrivate ? Icons.lock_open : Icons.lock, color: _private),
                title: Text(
                  _isPrivate ? 'New private tab' : 'New private session',
                  style: const TextStyle(color: _text),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _addTab(_homepage, private: true);
                },
              ),
              ListTile(
                leading: Icon(_desktopMode ? Icons.phone_android : Icons.desktop_windows, color: _text),
                title: Text(
                  _desktopMode ? 'Mobile site' : 'Desktop site',
                  style: const TextStyle(color: _text),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() {
                    _desktopMode = !_desktopMode;
                    _tabs[_activeIndex].isDesktop = _desktopMode;
                  });
                  final c = _tabs[_activeIndex].controller;
                  if (_desktopMode) {
                    c.setUserAgent(
                      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
                      '(KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
                    );
                  } else {
                    c.setUserAgent(null); // reset to default
                  }
                  c.reload();
                  _toast(_desktopMode ? 'Desktop mode' : 'Mobile mode');
                },
              ),
              ListTile(
                leading: const Icon(Icons.search, color: _text),
                title: const Text('Find in page', style: TextStyle(color: _text)),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() => _showFindBar = true);
                },
              ),
              ListTile(
                leading: const Icon(Icons.bookmark_add, color: _text),
                title: const Text('Bookmark this page', style: TextStyle(color: _text)),
                onTap: () {
                  Navigator.pop(ctx);
                  final t = _tabs[_activeIndex];
                  _saveBookmark(t.url, t.title);
                },
              ),
              ListTile(
                leading: const Icon(Icons.bookmarks, color: _text),
                title: const Text('Bookmarks', style: TextStyle(color: _text)),
                onTap: () {
                  Navigator.pop(ctx);
                  _showSaved('bookmarks');
                },
              ),
              ListTile(
                leading: const Icon(Icons.history, color: _text),
                title: const Text('History', style: TextStyle(color: _text)),
                onTap: () {
                  Navigator.pop(ctx);
                  _showSaved('history');
                },
              ),
              ListTile(
                leading: const Icon(Icons.share, color: _text),
                title: const Text('Share page', style: TextStyle(color: _text)),
                onTap: () {
                  Navigator.pop(ctx);
                  // Simple share via url_launcher or just copy for now
                  _toast('URL: ${_tabs[_activeIndex].url}');
                },
              ),
              ListTile(
                leading: const Icon(Icons.open_in_browser, color: _text),
                title: const Text('Open in external browser', style: TextStyle(color: _text)),
                onTap: () async {
                  Navigator.pop(ctx);
                  final uri = Uri.tryParse(_tabs[_activeIndex].url);
                  if (uri != null && await canLaunchUrl(uri)) {
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.settings, color: _text),
                title: const Text('Settings', style: TextStyle(color: _text)),
                onTap: () {
                  Navigator.pop(ctx);
                  _showSettings();
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Colors.redAccent),
                title: const Text('Clear browsing data', style: TextStyle(color: _text)),
                onTap: () async {
                  Navigator.pop(ctx);
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.remove('history');
                  for (final t in _tabs) {
                    await t.controller.clearCache();
                    await t.controller.clearLocalStorage();
                  }
                  _toast('Browsing data cleared');
                },
              ),
              ListTile(
                leading: const Icon(Icons.info_outline, color: _text),
                title: const Text('About / engine status', style: TextStyle(color: _text)),
                onTap: () {
                  Navigator.pop(ctx);
                  showDialog(
                    context: context,
                    builder: (_) => AlertDialog(
                      backgroundColor: _panel,
                      title: const Text('Blood Browser 0.2.0', style: TextStyle(color: _text)),
                      content: const Text(
                        'Flutter cross-platform shell.\n\n'
                        'Pages use the platform WebView.\n'
                        'Upstream Blood engine is not integrated.\n\n'
                        'Supports Android, iOS, and desktop targets.',
                        style: TextStyle(color: _muted),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('OK', style: TextStyle(color: _accent)),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showSaved(String key) async {
    if (_isPrivate) {
      _toast('Saved pages unavailable in private mode');
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(key) ?? [];
    if (list.isEmpty) {
      _toast('Nothing saved yet');
      return;
    }

    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: _panel,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  key == 'history' ? 'History' : 'Bookmarks',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _text),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final parts = list[i].split('|');
                    final title = parts.isNotEmpty ? parts[0] : 'Page';
                    final url = parts.length > 1 ? parts[1] : '';
                    return ListTile(
                      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _text)),
                      subtitle: Text(url, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _muted, fontSize: 12)),
                      onTap: () {
                        Navigator.pop(ctx);
                        _tabs[_activeIndex].controller.loadRequest(Uri.parse(url));
                      },
                    );
                  },
                ),
              ),
              TextButton(
                onPressed: () async {
                  await prefs.remove(key);
                  Navigator.pop(ctx);
                  _toast('Cleared');
                },
                child: const Text('Clear all', style: TextStyle(color: Colors.redAccent)),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showSettings() {
    showModalBottomSheet(
      context: context,
      backgroundColor: _panel,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('Settings', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _text)),
              ),
              ListTile(
                title: const Text('Homepage', style: TextStyle(color: _text)),
                subtitle: Text(_homepage, style: const TextStyle(color: _muted, fontSize: 12)),
                onTap: () {
                  Navigator.pop(ctx);
                  _editHomepage();
                },
              ),
              ListTile(
                title: const Text('Search engine', style: TextStyle(color: _text)),
                subtitle: Text(_searchEngine, style: const TextStyle(color: _muted, fontSize: 12)),
                onTap: () {
                  Navigator.pop(ctx);
                  _chooseSearchEngine();
                },
              ),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }

  void _editHomepage() {
    final controller = TextEditingController(text: _homepage);
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: _panel,
        title: const Text('Set homepage', style: TextStyle(color: _text)),
        content: TextField(
          controller: controller,
          style: const TextStyle(color: _text),
          decoration: const InputDecoration(
            hintText: 'https://...',
            hintStyle: TextStyle(color: _muted),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: _muted)),
          ),
          TextButton(
            onPressed: () {
              var val = controller.text.trim();
              if (val.isNotEmpty) {
                if (!val.startsWith('http')) val = 'https://$val';
                setState(() => _homepage = val);
                _savePrefs();
                _toast('Homepage saved');
              }
              Navigator.pop(context);
            },
            child: const Text('Save', style: TextStyle(color: _accent)),
          ),
        ],
      ),
    );
  }

  void _chooseSearchEngine() {
    final engines = ['google', 'duckduckgo', 'bing', 'yahoo'];
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: _panel,
        title: const Text('Search engine', style: TextStyle(color: _text)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: engines.map((e) {
            return ListTile(
              title: Text(e, style: const TextStyle(color: _text)),
              trailing: _searchEngine == e ? const Icon(Icons.check, color: _accent) : null,
              onTap: () {
                setState(() => _searchEngine = e);
                _savePrefs();
                Navigator.pop(context);
                _toast('Search engine: $e');
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_tabs.isEmpty) {
      return const Scaffold(
        backgroundColor: _bg,
        body: Center(child: CircularProgressIndicator(color: _accent)),
      );
    }

    final current = _tabs[_activeIndex];

    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Container(
              color: _bg,
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
              child: Column(
                children: [
                  // Brand row
                  Row(
                    children: [
                      const Text(
                        'BLOOD',
                        style: TextStyle(
                          color: _text,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const Text(
                        ' BROWSER',
                        style: TextStyle(color: _muted, fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                      if (_isPrivate) ...[
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: _private,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'PRIVATE',
                            style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                      const Spacer(),
                      GestureDetector(
                        onTap: _showTabSwitcher,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: _panel2,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${_tabs.length}',
                            style: const TextStyle(color: _text, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // Address bar
                  Container(
                    height: 46,
                    decoration: BoxDecoration(
                      color: _panel,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _addressController,
                            style: const TextStyle(color: _text, fontSize: 14),
                            decoration: const InputDecoration(
                              hintText: 'Search or enter address',
                              hintStyle: TextStyle(color: _muted),
                              border: InputBorder.none,
                              isDense: true,
                            ),
                            keyboardType: TextInputType.url,
                            textInputAction: TextInputAction.go,
                            onSubmitted: (_) => _navigate(),
                          ),
                        ),
                        TextButton(
                          onPressed: _navigate,
                          child: const Text('GO', style: TextStyle(color: _accent, fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  // Title
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      current.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: _muted, fontSize: 11),
                    ),
                  ),
                ],
              ),
            ),

            // Progress
            if (_progress > 0 && _progress < 1)
              LinearProgressIndicator(
                value: _progress,
                backgroundColor: _bg,
                color: _accent,
                minHeight: 2,
              ),

            // Find bar
            if (_showFindBar)
              Container(
                color: _panel,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _findController,
                        style: const TextStyle(color: _text, fontSize: 14),
                        decoration: const InputDecoration(
                          hintText: 'Find in page',
                          hintStyle: TextStyle(color: _muted),
                          border: InputBorder.none,
                          isDense: true,
                        ),
                        onSubmitted: (q) {
                          current.controller.runJavaScript(
                            "window.find('$q', false, false, true, false, true, false);",
                          );
                        },
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: _muted, size: 20),
                      onPressed: () => setState(() => _showFindBar = false),
                    ),
                  ],
                ),
              ),

            // WebView
            Expanded(
              child: WebViewWidget(controller: current.controller),
            ),

            // Bottom bar
            Container(
              color: _panel,
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _navButton(Icons.arrow_back_ios_new, () async {
                    if (await current.controller.canGoBack()) {
                      current.controller.goBack();
                    }
                  }),
                  _navButton(Icons.arrow_forward_ios, () async {
                    if (await current.controller.canGoForward()) {
                      current.controller.goForward();
                    }
                  }),
                  _navButton(Icons.refresh, () => current.controller.reload()),
                  _navButton(Icons.add, () => _addTab(_homepage, private: _isPrivate)),
                  _navButton(Icons.more_vert, _showMenu),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _navButton(IconData icon, VoidCallback onTap) {
    return IconButton(
      icon: Icon(icon, color: _text, size: 22),
      onPressed: onTap,
    );
  }

  @override
  void dispose() {
    _addressController.dispose();
    _findController.dispose();
    super.dispose();
  }
}
