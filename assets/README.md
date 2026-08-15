# Assets - Инструкция

## Структура папок

```
assets/
├── images/          <- закинь сюда логотипы и картинки
│   ├── logo.png           (192x192 для обычного использования)
│   ├── logo_splash.png    (512x512 для splash screen)
│   └── app_icon.png       (иконка приложения)
└── icons/            <- закинь сюда SVG иконки
    ├── user.svg
    ├── search.svg
    ├── chat.svg
    └── ...
```

## Как закинуть логотип

1. **Подготовь файлы:**
   - Логотип для splash screen: `logo_splash.png` (512x512px, PNG с альфа каналом)
   - Логотип обычный: `logo.png` (192x192px)
   - Иконка приложения: `app_icon.png` (192x192px)

2. **Скопируй файлы:**
   - Положи файлы в папку `assets/images/`

3. **Обнови splash screen (если нужно):**
   - Отредактируй `lib/features/splash/presentation/pages/splash_page.dart`
   - Замени `Icon(Icons.shopping_bag, ...)` на `Image.asset(AssetConstants.logoSplash)`

4. **Готово!** Приложение сразу подхватит логотип.

## Рекомендации по размерам

- **Logo для splash:** 512x512px (соотношение 1:1)
- **Logo обычный:** 192x192px
- **SVG иконки:** 24x24px - 48x48px
- **Формат:** PNG с альфа каналом для прозрачности
