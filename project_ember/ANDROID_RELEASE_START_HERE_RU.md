# Project Ember — подготовка Android Release

В проект добавлен профиль `Android Release ARM64` для Godot 4.7.2 / GL Compatibility.

## Что уже настроено

- Архитектура: только `arm64-v8a`.
- Версия приложения: `0.52.59`, Android `versionCode=52059` (перед публикацией сверить с Play Console).
- Название: `Project Ember`; иконка: `assets/project_ember_app_icon.png`.
- Ориентация: альбомная.
- Минимальный SDK: 24 (Android 7.0); целевой SDK: 36.
- Разрешения: отключён INTERNET, оставлен VIBRATE для тактильной отдачи.
- Сохранения: `SAVE_VERSION=1`.
- `export_presets.cfg`: Release ARM64. Значения keystore оставлены пустыми намеренно.

## Перед экспортом

1. Для воспроизводимой проверки текущей версии проекта использовался Godot 4.7.2 Stable. При смене версии движка сначала повтори точечные проверки и проверь совместимость Android export templates.
2. При экспорте из **Godot Android Editor на телефоне** установка отдельного JDK и Android SDK не требуется; нужны установленные Android export templates. При экспорте из desktop Godot 4.7.2 настрой Java SDK Path (OpenJDK 17) и Android SDK Path с platform-tools, build-tools и Android Platform 36.
3. В Project → Export открой `Android Release ARM64`.
4. Замени `Package / Unique Name` (`com.example.projectember`) на уникальный applicationId, принадлежащий издателю. Если приложение уже публиковалось, сохрани прежний package name.
5. Убедись, что `version/code` больше последнего опубликованного versionCode. Сейчас в preset стоит 52059.
6. В Keystore → Release укажи путь к собственному release-keystore, alias и пароль. В этом проекте никаких ключей, паролей и файлов подписи нет.
7. В окне экспорта отключи `Export With Debug` и выбери Release export. Этот флажок относится к действию экспорта и не хранится как постоянная настройка preset.
8. Экспортируй APK для ручной проверки. Для Google Play подготовь AAB и используй production signing.

## Журнал ошибок

Настройки → Диагностика → `СКОПИРОВАТЬ ЖУРНАЛ ОШИБОК`.
Файл: `user://project_ember_errors.log`, максимум 128 КиБ. Журнал содержит только события, переданные приложением через `EmberDiagnostics`; он не заменяет Android logcat и не может сохранить причину нативного вылета.

## Важные ограничения

- APK в Pass 41 не экспортировался. Android Release Readiness проверил конфигурацию preset, но не заменяет фактический экспорт и установку на устройстве.
- Package ID пока шаблонный и требует замены владельцем приложения.
- `versionCode=52059` требует сверки с фактической историей публикаций.
- Android не предоставляет Godot `NOTIFICATION_OS_MEMORY_WARNING`; при критической нехватке RAM система может завершить процесс без callback. Сохранение при потере фокуса снижает риск потери прогресса, но не гарантирует запись при мгновенном убийстве процесса.
- Отключение файлов в export filter не удаляет их из исходного проекта. Кандидаты приведены в `reports/ANDROID_RELEASE_READINESS_AUDIT_RU.md`.

Полная проверка и ручной релизный чек-лист:
- `reports/ANDROID_RELEASE_READINESS_AUDIT_RU.md`
- `reports/ANDROID_RELEASE_CHECKLIST_RU.md`
