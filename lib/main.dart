import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(title: const Text("Selection Demo")),
        body: const MySelectionPage(),
      ),
    );
  }
}

class MySelectionPage extends StatefulWidget {
  const MySelectionPage({super.key});

  @override
  State<MySelectionPage> createState() => _MySelectionPageState();
}

class _MySelectionPageState extends State<MySelectionPage> {
  // 文本选择相关
  String? _selectedText;
  GlobalKey? _selectableTextKey;
  DateTime? _lastDragTime;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: _buildSelectableText("这里是一段可选择的文本，长按应该全选并显示菜单。", true),
    );
  }

  // 构建可选择的文本
  Widget _buildSelectableText(String message, bool left) {
    // 构建 TextSpan 列表（支持电话号码和链接）
    List<TextSpan> spans = _buildTextSpans(message);
    _selectableTextKey = GlobalKey();

    return SelectableText.rich(
      key: _selectableTextKey,
      TextSpan(children: spans),
      style: TextStyle(
        color: left ? Color(0xFF333333) : Colors.white,
        fontSize: 14,
      ),
      contextMenuBuilder: (context, editableTextState) {
        // 菜单弹出时，判断触发方式：
        // 1. 长按触发 → 自动全选文本
        // 2. 拖动句柄触发（最近有拖动操作）→ 保持当前选择，不自动全选
        WidgetsBinding.instance.addPostFrameCallback((_) {
          // 确保 widget 仍然挂载
          if (!mounted) return;

          final currentValue = editableTextState.textEditingValue;
          final textLength = currentValue.text.length;
          if (textLength > 0) {
            final selection = currentValue.selection;

            // 判断是否是拖动句柄触发：如果最近500ms内有拖动操作，且当前选择不是全选，则保持当前选择
            final now = DateTime.now();
            final isRecentDrag =
                _lastDragTime != null &&
                now.difference(_lastDragTime!) <
                    const Duration(milliseconds: 500) &&
                !selection.isCollapsed &&
                (selection.baseOffset != 0 ||
                    selection.extentOffset != textLength);

            // 如果不是最近拖动句柄触发的（即长按触发），则自动全选
            // 如果是拖动句柄触发的，则保持当前选择不变
            if (!isRecentDrag) {
              final newSelection = TextSelection(
                baseOffset: 0,
                extentOffset: textLength,
              );
              editableTextState.userUpdateTextEditingValue(
                TextEditingValue(
                  text: currentValue.text,
                  selection: newSelection,
                ),
                SelectionChangedCause.toolbar,
              );
            }
          }
        });
        return _buildTextSelectionMenu(context, editableTextState, message);
      },
      onSelectionChanged: (selection, cause) {
        // 如果是拖动句柄触发的，记录时间戳
        if (cause == SelectionChangedCause.drag) {
          _lastDragTime = DateTime.now();
        }

        if (selection.isValid && !selection.isCollapsed) {
          _selectedText = selection.textInside(message);
        } else {
          _selectedText = null;
        }
      },
    );
  }

  // 清除文本选择
  void _clearTextSelection() {
    _selectedText = null;
    // 通过重新构建来清除选择
    setState(() {});
  }

  // 构建文本片段（支持电话号码和链接）
  List<TextSpan> _buildTextSpans(String message) {
    List<TextSpan> spans = [];
    int start = 0;

    final RegExp regExp;
    if (message.contains("http")) {
      regExp = RegExp(r'(http|https):\/\/([\w.]+\/?)\S*', caseSensitive: false);
    } else {
      // 7位以上的数字以及(010)或010-或400开头的电话号码类型都标注为蓝色
      regExp = RegExp(
        r'(\(0\d{2}\)\d{8})|(0\d{2}-\d{8})|(\(0\d{3}\)\d{7})|(0\d{3}-\d{7})|(400-\d{3}-\d{4})|(\d{7,})',
      );
    }

    final matches = regExp.allMatches(message);

    // 如果没有匹配项，直接返回普通文本
    if (matches.isEmpty) {
      spans.add(TextSpan(text: message));
      return spans;
    }

    for (final match in matches) {
      if (match.start > start) {
        spans.add(TextSpan(text: message.substring(start, match.start)));
      }
      spans.add(
        TextSpan(
          text: message.substring(match.start, match.end),
          style: const TextStyle(color: Colors.blue),
          recognizer: TapGestureRecognizer()
            ..onTap = () async {
              String jumpUrl = "${match.group(0)}";
              _handleLinkTap(jumpUrl);
            },
        ),
      );
      start = match.end;
    }

    if (start < message.length) {
      spans.add(TextSpan(text: message.substring(start)));
    }

    return spans;
  }

  // 处理链接点击
  void _handleLinkTap(String jumpUrl) async {}

  // 构建文本选择菜单
  Widget _buildTextSelectionMenu(
    BuildContext context,
    EditableTextState editableTextState,
    String fullText,
  ) {
    final selectedText = _selectedText ?? '';
    final anchors = editableTextState.contextMenuAnchors;

    // 构建菜单项数据
    List<Map<String, dynamic>> menuItems = [
      {
        'icon': Icons.file_copy_rounded,
        'title': '复制',
        'onTap': () {
          if (selectedText.isNotEmpty) {
            Clipboard.setData(ClipboardData(text: selectedText));
          }
        },
      },
      {
        'icon': Icons.near_me,
        'title': '转发',
        'onTap': () {
          if (selectedText.isNotEmpty) {
            editableTextState.hideToolbar();
            _clearTextSelection();
            _handleTextMenuAction("转发", selectedText);
          }
        },
      },
      {
        'icon': Icons.playlist_add_check_circle,
        'title': '多选',
        'onTap': () {
          editableTextState.hideToolbar();
          _clearTextSelection();
        },
      },
      {
        'icon': CupertinoIcons.quote_bubble_fill,
        'title': '引用',
        'onTap': () {
          editableTextState.hideToolbar();
          _clearTextSelection();
        },
      },

      {
        'icon': Icons.delete,
        'title': '删除',
        'onTap': () {
          editableTextState.hideToolbar();
          _clearTextSelection();
        },
      },
      {
        'icon': Icons.report,
        'title': '举报',
        'onTap': () {
          editableTextState.hideToolbar();
          _clearTextSelection();
        },
      },
    ];

    // 使用自定义菜单样式
    return _WeChatStyleTextSelectionMenu(
      // isLeftBubble: false,
      anchors: anchors,
      menuItems: menuItems,
      onDismiss: () {
        editableTextState.hideToolbar();
        _clearTextSelection();
      },
      onItemTap: (onTap) {
        editableTextState.hideToolbar();
        _clearTextSelection();
        onTap();
      },
      buildMenuItem: _buildMenuItem,
    );
  }

  // 构建菜单项（图标在上，文字在下）
  Widget _buildMenuItem({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 0, vertical: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: Colors.white),
            SizedBox(height: 4),
            Text(title, style: TextStyle(color: Colors.white, fontSize: 12)),
          ],
        ),
      ),
    );
  }

  // 处理文本菜单操作
  void _handleTextMenuAction(String action, String selectedText) async {
    if (action == "转发") {}
  }
}

// 微信风格的文本选择菜单
class _WeChatStyleTextSelectionMenu extends StatelessWidget {
  // final bool isLeftBubble;
  final TextSelectionToolbarAnchors anchors;
  final List<Map<String, dynamic>> menuItems;
  final VoidCallback onDismiss;
  final Function(VoidCallback) onItemTap;
  final Widget Function({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  })
  buildMenuItem;

  const _WeChatStyleTextSelectionMenu({
    // required this.isLeftBubble,
    required this.anchors,
    required this.menuItems,
    required this.onDismiss,
    required this.onItemTap,
    required this.buildMenuItem,
  });

  @override
  Widget build(BuildContext context) {
    // 计算菜单位置（在选中文本上方）
    final double screenWidth = MediaQuery.of(context).size.width;
    final double menuX = screenWidth / 8;
    final double menuWidth = screenWidth / 1.3;
    // 使用 primaryAnchor 的 y 坐标，在选中文本上方显示
    final double menuY = anchors.primaryAnchor.dy - 150.0;

    // 计算选中文本的中心位置（相对于屏幕）
    final double selectedTextCenterX = anchors.primaryAnchor.dx;
    // 计算箭头相对于菜单的位置（选中文本中心 - 菜单左边缘）
    final double arrowOffsetX = selectedTextCenterX - menuX;
    // 限制箭头位置在菜单范围内（考虑箭头宽度）
    final double arrowWidth = 10;
    final double clampedArrowX =
        arrowOffsetX.clamp(arrowWidth / 2, menuWidth - arrowWidth / 2) -
        arrowWidth / 2;

    return _MenuOverlay(
      // isLeftBubble: isLeftBubble,
      onDismiss: onDismiss,
      menuX: menuX,
      menuY: menuY,
      menuWidth: menuWidth,
      clampedArrowX: clampedArrowX,
      arrowWidth: arrowWidth,
      menuItems: menuItems,
      buildMenuItem: buildMenuItem,
      onItemTap: onItemTap,
    );
  }
}

// 箭头绘制
class _TrianglePainter extends CustomPainter {
  final Color color;

  _TrianglePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, size.height)
      ..lineTo(size.width, 0);
    path.close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// 支持文本选择句柄拖动的菜单遮罩层
class _MenuOverlay extends StatefulWidget {
  // final bool isLeftBubble;
  final VoidCallback onDismiss;
  final double menuX;
  final double menuY;
  final double menuWidth;
  final double clampedArrowX;
  final double arrowWidth;
  final List<Map<String, dynamic>> menuItems;
  final Widget Function({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  })
  buildMenuItem;
  final Function(VoidCallback) onItemTap;

  const _MenuOverlay({
    // required this.isLeftBubble,
    required this.onDismiss,
    required this.menuX,
    required this.menuY,
    required this.menuWidth,
    required this.clampedArrowX,
    required this.arrowWidth,
    required this.menuItems,
    required this.buildMenuItem,
    required this.onItemTap,
  });

  @override
  State<_MenuOverlay> createState() => _MenuOverlayState();
}

class _MenuOverlayState extends State<_MenuOverlay> {
  Offset? _pointerDownPosition;
  bool _isDragging = false;
  bool _hasMoved = false;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // 遮罩层：使用 Listener 检测拖动，只在点击时关闭菜单
        Positioned.fill(
          child: Listener(
            onPointerDown: (PointerDownEvent event) {
              _pointerDownPosition = event.position;
              _isDragging = false;
              _hasMoved = false;
            },
            onPointerMove: (PointerMoveEvent event) {
              if (_pointerDownPosition != null && mounted) {
                final delta = (event.position - _pointerDownPosition!).distance;
                if (delta > 8) {
                  // 移动距离超过8像素，认为是拖动操作
                  _hasMoved = true;
                  if (!_isDragging) {
                    setState(() {
                      _isDragging = true;
                    });
                  }
                }
              }
            },
            onPointerUp: (PointerUpEvent event) {
              if (!mounted) return;
              // 只有在非拖动的情况下才关闭菜单
              if (!_hasMoved && _pointerDownPosition != null) {
                final delta = (event.position - _pointerDownPosition!).distance;
                if (delta < 10) {
                  // 移动距离小于10像素，认为是点击
                  widget.onDismiss();
                }
              }
              _pointerDownPosition = null;
              _isDragging = false;
              _hasMoved = false;
            },
            onPointerCancel: (PointerCancelEvent event) {
              if (!mounted) return;
              _pointerDownPosition = null;
              _isDragging = false;
              _hasMoved = false;
            },
            // 使用 translucent 允许事件穿透到文本选择句柄
            behavior: HitTestBehavior.translucent,
            child: IgnorePointer(
              // 在拖动时忽略指针事件，让文本选择句柄处理
              ignoring: _isDragging,
              child: GestureDetector(
                onTap: widget.onDismiss,
                behavior: HitTestBehavior.translucent,
                child: Container(color: Colors.transparent),
              ),
            ),
          ),
        ),
        // 菜单内容
        Positioned(
          left: widget.menuX,
          top: widget.menuY,
          child: Material(
            color: Colors.transparent,
            elevation: 0,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: widget.menuWidth,
                  padding: EdgeInsets.symmetric(horizontal: 0, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFF4C4C4C),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: GridView.count(
                    crossAxisCount: 5,
                    padding: EdgeInsets.zero,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    children: widget.menuItems
                        .map(
                          (item) => widget.buildMenuItem(
                            icon: item['icon'] as IconData,
                            title: item['title'] as String,
                            onTap: () {
                              widget.onItemTap(item['onTap'] as VoidCallback);
                            },
                          ),
                        )
                        .toList(),
                  ),
                ),
                // 箭头，根据选中文本位置动态调整
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: EdgeInsets.only(left: widget.clampedArrowX),
                    child: CustomPaint(
                      size: Size(widget.arrowWidth, 7),
                      painter: _TrianglePainter(color: const Color(0xFF4C4C4C)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
