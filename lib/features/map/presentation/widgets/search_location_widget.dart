import 'package:flutter/material.dart';

/// Виджет поиска на карте
class SearchLocationWidget extends StatefulWidget {
  final String? initialQuery;
  final ValueChanged<String> onSearch;
  final VoidCallback? onClear;
  final int markersCount;
  final bool isSearching;

  const SearchLocationWidget({
    super.key,
    this.initialQuery,
    required this.onSearch,
    this.onClear,
    this.markersCount = 0,
    this.isSearching = false,
  });

  @override
  State<SearchLocationWidget> createState() => _SearchLocationWidgetState();
}

class _SearchLocationWidgetState extends State<SearchLocationWidget> {
  late TextEditingController _controller;
  bool _showClear = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialQuery);
    _showClear = _controller.text.isNotEmpty;
    _controller.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    setState(() {
      _showClear = _controller.text.isNotEmpty;
    });
  }

  void _onClear() {
    _controller.clear();
    widget.onClear?.call();
  }

  void _onSubmit(String value) {
    if (value.trim().isNotEmpty) {
      widget.onSearch(value.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          // Иконка поиска / загрузки
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: widget.isSearching
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(Icons.search, color: Colors.grey[600], size: 20),
          ),

          // Текстовое поле
          Expanded(
            child: TextField(
              controller: _controller,
              onSubmitted: _onSubmit,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Поиск на карте...',
                hintStyle: TextStyle(color: Colors.grey[400]),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 14,
                ),
              ),
            ),
          ),

          // Кнопка очистки
          if (_showClear)
            IconButton(
              onPressed: _onClear,
              icon: Icon(Icons.close, color: Colors.grey[600], size: 20),
              splashRadius: 20,
            ),

          // Счётчик результатов
          if (widget.markersCount > 0) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(
                color: Theme.of(context).primaryColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${widget.markersCount}',
                style: TextStyle(
                  color: Theme.of(context).primaryColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
