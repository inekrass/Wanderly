# Полуавтоматизированное наполнение каталога

Для сбора нужен Python 3.10 или новее. Для оптимизации JPEG нужен macOS с системной утилитой `sips`. Команды запускаются из корня репозитория.

## Получение кандидатов

```sh
python3 scripts/wiki_catalog/collect.py GE --output coursework-local/georgia-review
```

В `countries.json` указаны коды стран, язык и страницы Wikivoyage, языки меток Wikidata. Для новой страны добавьте один профиль с небольшой подборкой страниц. `collection.json` содержит исходные записи с привязкой к ревизиям путеводителя, координатами и QID при наличии. Отберите посещаемые места и сверьте QID. Если QID неизвестен, его можно опустить и при наличии указать точные `page` и `listing`. `page` без совпавшей записи сохраняет ссылку на региональный контекст. Пример файла отбора:

```json
[
  {
    "id": "ge-jvari",
    "wikidataId": "Q1262226",
    "page": "Mtskheta",
    "photos": ["File:Jvari Mtskheta.jpg"]
  }
]
```

```sh
python3 scripts/wiki_catalog/collect.py GE \
  --selection coursework-local/georgia-review/editorial-input.json \
  --output coursework-local/georgia-review
```

Сборщик дополняет выбранные записи данными Wikidata и метаданными Commons. Он помечает пробелы и расхождения координат; проверенные редактором решения хранятся отдельно от перезаписываемых выгрузок. При ошибках источника скрипт сохраняет доступные данные и возвращает ненулевой код. Запросы выполняются последовательно с паузами, учитывают `maxlag` и кешируются в каталоге вывода. При HTTP 429, 503 или `maxlag` продолжите позже с тем же кешем.

## Подготовка фотографий

Из полученного `photo-selection.json` выберите только нужные группы или файлы. В одной партии допускается до 24 конкретных заголовков `File:`.

```sh
python3 scripts/wiki_catalog/collect_photos.py \
  coursework-local/georgia-review/photos/selection.json \
  coursework-local/georgia-review/photos
```

Результаты — JPEG в `candidates/` и `proposed.json` с атрибуцией, обработкой и причинами отказов. Проверьте соответствие кадров объекту, похожие ракурсы и ограничения повторного использования на странице файла. Для текста редактор проверяет названия, регионы, точки на карте и источники, назначает категории Interest и обосновывает tier. Оба скрипта служат подготовке материалов, импорт в приложение остаётся отдельным шагом.

```sh
PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s scripts/wiki_catalog -v
```
