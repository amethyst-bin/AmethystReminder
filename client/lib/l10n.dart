import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart' as p;

class RussianPrismStrings extends p.UiLocalizations {
  @override
  String get back => 'Назад';
  @override
  String get cancel => 'Отмена';
  @override
  String get clearSearch => 'Очистить поиск';
  @override
  String get close => 'Закрыть';
  @override
  String get copy => 'Копировать';
  @override
  String get cut => 'Вырезать';
  @override
  String get dialog => 'Диалог';
  @override
  String get hidePassword => 'Скрыть пароль';
  @override
  String get more => 'Ещё';
  @override
  String get noSearchResults => 'Ничего не найдено';
  @override
  String get paste => 'Вставить';
  @override
  String get reset => 'Сбросить';
  @override
  String get select => 'Выбрать';
  @override
  String get search => 'Поиск';
  @override
  String get selectAll => 'Выбрать всё';
  @override
  String get showLess => 'Свернуть';
  @override
  String get showMore => 'Показать ещё';
  @override
  String get showPassword => 'Показать пароль';
  @override
  String get sort => 'Сортировка';
  @override
  String get submit => 'Готово';
}

class PrismStringsDelegate extends LocalizationsDelegate<p.UiLocalizations> {
  const PrismStringsDelegate();
  @override
  bool isSupported(Locale locale) => true;
  @override
  Future<p.UiLocalizations> load(Locale locale) =>
      SynchronousFuture(RussianPrismStrings());
  @override
  bool shouldReload(PrismStringsDelegate old) => false;
}
