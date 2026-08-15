enum CategoryAction {
  browse,
  post;

  String get apiValue => name;

  static CategoryAction fromApiValue(String? value) {
    return switch (value) {
      'post' => CategoryAction.post,
      _ => CategoryAction.browse,
    };
  }
}
