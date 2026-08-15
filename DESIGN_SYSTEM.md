# LocalLink Design System

Документ описывает дизайн-систему, выведенную из auth-страниц (welcome / login / register) и применённую к страницам постинга событий, запросов, заметок. Цель — единый визуальный язык для всего приложения.

---

## 1. Цветовые токены

| Название | HEX | Применение |
|---|---|---|
| `_kBg` | `#F1F5FA` | Фон страницы, фон полей, фон карточек, фон кнопок карты |
| `_kCardBg` | `#F7F9FC` | Приподнятые карточки форм (используется в auth) |
| `_kBorder` | `#D8E2ED` | Рамка неактивных чипов, карточек, панелей, разделитель |
| `_kPrimary` | `#2E6DA4` | CTA-кнопки, активные чипы, иконки, слайдер, значки карты |
| `_kPriDim` | `#8AAFC8` | Задизейбленная кнопка publish |
| `_kTxtH` | `#1E3552` | Заголовки, значение инпута, иконка стрелки назад |
| `_kTxtSub` | `#60778F` | Второстепенный текст, лейбл неактивного чипа |
| `_kTxtMeta` | `#7A8EA4` | Hint-текст, floating label, метаданные |
| `_kError` | `#EF4444` | Ошибки валидации |

> **Правило:** нигде в UI не используем `Colors.white` как фон — только `#F1F5FA`. `Colors.white` допустим лишь для текста поверх тёмного фона.

---

## 2. Типографика

Единственный шрифт — `AdaptiveFonts.soraLike()`. `GoogleFonts.balsamiqSans` полностью удалён из страниц постинга и auth.

| Роль | fontSize | fontWeight | color |
|---|---|---|---|
| Заголовок секции | 15 | w700 | `#1E3552` |
| Значение поля / тело | 15–17 | w600 | `#1E3552` |
| Floating label | 13 | regular | `#7A8EA4` |
| Hint-текст | 13–15 | regular | `#7A8EA4` |
| Текст кнопки | 14–15 | w600 | `Colors.white` |
| Мета / подпись | 12–13 | regular | `#7A8EA4` |
| Лейбл чипа (неактивный) | 12 | w600 | `#60778F` |
| Лейбл чипа (активный) | 12 | w600 | `Colors.white` |

```dart
// Пример
AdaptiveFonts.soraLike(
  fontSize: 15,
  fontWeight: FontWeight.w700,
  color: const Color(0xFF1E3552),
)
```

---

## 3. Scaffold / фон страницы

```dart
Scaffold(
  backgroundColor: const Color(0xFFF1F5FA),
)
```

---

## 4. Кнопка «Назад»

### Вариант A — поверх контента (Positioned overlay)
Используется в `PostMapComposePage`, `PostFullscreenLocationPicker`.

```dart
Positioned(
  left: 10,
  top: 10,
  child: SafeArea(
    bottom: false,
    child: Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      clipBehavior: Clip.hardEdge,
      child: IconButton(
        icon: const Icon(
          Icons.arrow_back_ios_new_rounded,
          size: 20,
          color: Color(0xFF1E3552),
        ),
        onPressed: _navigateBack,
        splashRadius: 24,
        padding: const EdgeInsets.all(8),
        constraints: const BoxConstraints(),
      ),
    ),
  ),
)
```

### Вариант B — в AppBar (auth-страницы)
```dart
AppBar(
  backgroundColor: Colors.transparent,
  elevation: 0,
  scrolledUnderElevation: 0,
  leading: IconButton(
    icon: const Icon(
      Icons.arrow_back_ios_new_rounded,
      size: 20,
      color: Color(0xFF1E3552), // _kTxtH
    ),
    onPressed: ...,
  ),
)
```

> **Правило:** кнопка всегда прозрачный круг с `Icons.arrow_back_ios_new_rounded` цвета `#1E3552`. Никаких рамок, текста «Назад», белого фона.

---

## 5. Текстовые поля (standalone)

Поля сливаются с фоном страницы — нет видимой рамки в покое, появляется `#2E6DA4` при фокусе.

```dart
TextFormField(
  style: AdaptiveFonts.soraLike(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: const Color(0xFF1E3552),
  ),
  decoration: InputDecoration(
    labelText: 'Заголовок',
    labelStyle: AdaptiveFonts.soraLike(fontSize: 13, color: const Color(0xFF7A8EA4)),
    filled: true,
    fillColor: const Color(0xFFF1F5FA),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide.none,
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide.none,
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: Color(0xFF2E6DA4), width: 1.5),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: Color(0xFFEF4444)),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: Color(0xFFEF4444), width: 1.5),
    ),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
  ),
)
```

---

## 6. Inline-поля (внутри карточки)

Не имеют рамки ни в каком состоянии, но **обязательно** задаём `filled: true, fillColor: #F1F5FA` — иначе Flutter покажет белый фон из темы.

```dart
decoration: InputDecoration(
  hintText: hint,
  hintStyle: AdaptiveFonts.soraLike(fontSize: 15, color: const Color(0xFF7A8EA4)),
  filled: true,
  fillColor: const Color(0xFFF1F5FA),
  isDense: true,
  contentPadding: EdgeInsets.zero,
  border: InputBorder.none,
  enabledBorder: InputBorder.none,
  focusedBorder: InputBorder.none,
  errorBorder: InputBorder.none,
  focusedErrorBorder: InputBorder.none,
),
```

---

## 7. Карточка-контейнер (Input Shell)

Группирует несколько связанных контролов (чипы + инпут, слайдер и т.д.).

```dart
Container(
  width: double.infinity,
  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
  decoration: BoxDecoration(
    color: const Color(0xFFF1F5FA),
    borderRadius: BorderRadius.circular(14),
    border: Border.all(color: const Color(0xFFD8E2ED)), // опционально
  ),
  child: child,
)
```

> Рамку `#D8E2ED` ставим когда внутри есть интерактивные элементы (чипы, слайдер). Для «сухих» карточек рамку можно опустить.

---

## 8. Чипы (переключатель из двух вариантов)

### Шаблон одного чипа
```dart
Material(
  color: selected ? const Color(0xFF2E6DA4) : const Color(0xFFF1F5FA),
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(10),
    side: BorderSide(
      color: selected ? const Color(0xFF2E6DA4) : const Color(0xFFD8E2ED),
    ),
  ),
  child: InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(10),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      child: Text(
        label,
        style: AdaptiveFonts.soraLike(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: selected ? Colors.white : const Color(0xFF60778F),
        ),
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    ),
  ),
)
```

### Раскладка чип-ряда (2 : 1 : 1)
```dart
Row(
  children: [
    Expanded(flex: 2, child: Text(sectionLabel, ...)), // 50% — название секции
    Expanded(flex: 1, child: chip1),                    // 25%
    const SizedBox(width: 8),
    Expanded(flex: 1, child: chip2),                    // 25%
  ],
)
```

> `maxLines: 1` + `overflow: TextOverflow.ellipsis` на лейблах чипов обязательны — предотвращает перенос на мелких экранах и при длинных переводах.

---

## 9. Inline-контрол под чипами (цена / лимит)

После Row с чипами, перед inline-полем, всегда ставим отступ + разделитель:

```dart
if (conditionIsActive) ...[
  const SizedBox(height: 16),
  const Divider(height: 1, color: Color(0xFFD8E2ED)),
  const SizedBox(height: 12),
  TextFormField(...), // inline-поле
],
```

---

## 10. Кнопки-счётчики ± (people limit)

```dart
Widget _buildPeopleCounterButton({required IconData icon, required VoidCallback onTap}) {
  return GestureDetector(
    onTap: onTap,
    child: Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: const Color(0xFFD8E2ED),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(icon, size: 18, color: const Color(0xFF2E6DA4)),
    ),
  );
}
```

---

## 11. Слайдер

```dart
SliderTheme(
  data: SliderTheme.of(context).copyWith(
    activeTrackColor: const Color(0xFF2E6DA4),
    inactiveTrackColor: const Color(0xFFD8E2ED),
    thumbColor: const Color(0xFF2E6DA4),
    overlayColor: const Color(0x1F2E6DA4),
    trackHeight: 3,
    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
  ),
  child: Slider(value: ..., onChanged: ...),
)
```

---

## 12. Бейдж (значение + единица)

Используется для отображения текущего значения радиуса, цены и т.п.

```dart
Container(
  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
  decoration: BoxDecoration(
    color: const Color(0xFF2E6DA4),
    borderRadius: BorderRadius.circular(10),
  ),
  child: Text(
    '$value ${l10n.mapKmUnit}', // локализованная единица измерения
    style: const TextStyle(
      fontFamily: 'Sora',
      fontSize: 12,
      fontWeight: FontWeight.w700,
      color: Colors.white,
    ),
  ),
)
```

> Единицы измерения (км / km) всегда через локализацию — ключ `mapKmUnit` (EN: `km`, RU: `км`, UZ: `km`).

---

## 13. Основная кнопка действия (Publish / Confirm)

```dart
SizedBox(
  width: double.infinity,
  height: 50,
  child: ElevatedButton(
    onPressed: isLoading ? null : _submit,
    style: ElevatedButton.styleFrom(
      backgroundColor: const Color(0xFF2E6DA4),
      disabledBackgroundColor: const Color(0xFF8AAFC8),
      foregroundColor: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    child: Text(
      label,
      style: AdaptiveFonts.soraLike(fontSize: 15, fontWeight: FontWeight.w600),
    ),
  ),
)
```

---

## 14. Иконочные круглые кнопки (оверлей карты)

Применяется для GPS, замка, раскрытия карты — как в мини-карте, так и в полноэкранном пикере.

```dart
Material(
  color: const Color(0xFFF1F5FA),
  borderRadius: BorderRadius.circular(22),
  elevation: 2,
  child: InkWell(
    borderRadius: BorderRadius.circular(22),
    onTap: onTap,
    child: SizedBox(
      width: 43,
      height: 43,
      child: Icon(icon, size: 22, color: const Color(0xFF2E6DA4)),
    ),
  ),
)
```

> Размер 43×43 — единый для мини-карты и полноэкранного пикера.

---

## 15. Строка поиска (полноэкранный пикер карты)

```dart
Container(
  height: 46,
  decoration: BoxDecoration(
    color: const Color(0xFFF1F5FA),
    borderRadius: BorderRadius.circular(14),
    border: Border.all(color: const Color(0xFFD8E2ED)),
    boxShadow: const [
      BoxShadow(color: Color(0x14000000), blurRadius: 8, offset: Offset(0, 2)),
    ],
  ),
  child: TextField(
    style: const TextStyle(fontFamily: 'Sora', fontSize: 14, color: Color(0xFF1E3552)),
    decoration: InputDecoration(
      hintStyle: const TextStyle(fontFamily: 'Sora', fontSize: 14, color: Color(0xFF7A8EA4)),
      border: InputBorder.none,
      prefixIcon: Icon(Icons.search_rounded, size: 20, color: Color(0xFF60778F)),
    ),
  ),
)
```

---

## 16. Нижняя панель (полноэкранный пикер карты)

```dart
Container(
  padding: const EdgeInsets.all(12),
  decoration: BoxDecoration(
    color: const Color(0xFFF1F5FA),
    borderRadius: BorderRadius.circular(16),
    border: Border.all(color: const Color(0xFFD8E2ED)),
    boxShadow: const [
      BoxShadow(color: Color(0x1A000000), blurRadius: 14, offset: Offset(0, 6)),
    ],
  ),
  child: Column(children: [
    // адрес, слайдер радиуса, кнопка подтверждения, карточки режима карты
  ]),
)
```

---

## 17. Карточки режима карты (схема / гибрид / спутник)

```dart
AnimatedContainer(
  duration: const Duration(milliseconds: 160),
  height: 56,
  decoration: BoxDecoration(
    color: active
        ? const Color(0xFF2E6DA4).withValues(alpha: 0.12)
        : const Color(0xFFF1F5FA),
    borderRadius: BorderRadius.circular(12),
    border: Border.all(
      color: active ? const Color(0xFF2E6DA4) : const Color(0xFFD8E2ED),
    ),
  ),
  child: Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Icon(icon, size: 16, color: active ? Color(0xFF2E6DA4) : Color(0xFF60778F)),
      SizedBox(width: 6),
      Text(title,
        style: TextStyle(
          fontFamily: 'Sora', fontSize: 12, fontWeight: FontWeight.w600,
          color: active ? Color(0xFF2E6DA4) : Color(0xFF60778F),
        ),
        maxLines: 1, overflow: TextOverflow.ellipsis,
      ),
    ],
  ),
)
```

---

## 18. Позиционирование GPS-кнопки в полноэкранном пикере

Кнопка GPS расположена с отступом `bottom: 290 + bottomInset` — выше нижней панели даже когда та содержит слайдер радиуса.

```dart
Positioned(
  right: 14,
  bottom: 290 + bottomInset,
  child: _buildMyLocationButton(),
)
```

---

## 19. Локализация

- Никогда не хардкодить единицы измерения и строки интерфейса.
- Ключ `mapKmUnit`: EN → `km`, RU → `км`, UZ → `km`.
- Короткие ключи для чипов предотвращают overflow: `mapParticipationType` → «Format» / «Формат», `mapParticipantLimit` → «Capacity» / «Лимит».

---

## 20. Чеклист при создании новой страницы

- [ ] `Scaffold(backgroundColor: Color(0xFFF1F5FA))`
- [ ] Кнопка назад — прозрачный круг, `arrow_back_ios_new_rounded`, цвет `#1E3552`
- [ ] Все поля — `filled: true, fillColor: #F1F5FA`, радиус 14, без рамки в покое
- [ ] Inline-поля — добавить `filled: true, fillColor: #F1F5FA` даже при `InputBorder.none`
- [ ] Шрифт — только `AdaptiveFonts.soraLike()`, нет `GoogleFonts.*`
- [ ] Активный акцент — `#2E6DA4`, задизейбленный — `#8AAFC8`
- [ ] Иконочные кнопки карты — `#F1F5FA` фон, 43×43, `#2E6DA4` иконка
- [ ] Слайдер — `#2E6DA4` / `#D8E2ED`
- [ ] Единицы измерения через `l10n`
- [ ] Чипы — `maxLines: 1, overflow: ellipsis`
- [ ] Разделитель перед inline-полем под чипами: `height: 16` + `Divider(#D8E2ED)` + `height: 12`
