# System Monitor for Omarchy

A desktop widget with live CPU and RAM graphs, CPU temperature, battery charge, free space on the home filesystem, and system uptime. It sits at the bottom left of the desktop, behind application windows, and uses the active Omarchy theme and font. The interface is available in English and Russian.

The widget samples local Linux metrics every second. The graphs accumulate up to two minutes of history after startup. CPU temperature requires a supported sensor (`k10temp`, `coretemp`, or `zenpower`). The battery reading appears when Linux reports a battery with charge information.

With external power connected, the widget shows battery voltage, charging current, and charging power when available. These are battery readings. If Linux reports voltage and current but no power sensor, the widget calculates watts as volts × amps. Current and power show a dash when the battery is not charging or the readings are unavailable.

## Install

Requires the Quickshell-based Omarchy shell with plugin support and Python 3. Verified on Omarchy 4.6.0.

```sh
omarchy plugin add https://github.com/PolyakovYan11/omarchy-system-monitor.git --enable
```

Open an empty workspace to see the widget. To hide it for the current shell session or show it again, run `omarchy shell systemMonitor toggle`. For a persistent change, use `omarchy plugin disable local.system-monitor` or `omarchy plugin enable local.system-monitor`.

## Русский

Виджет для рабочего стола Omarchy показывает графики загрузки процессора и памяти, температуру процессора, заряд батареи, свободное место в домашнем разделе и время работы системы. Данные обновляются каждую секунду. Карточка находится в левом нижнем углу рабочего стола и подстраивается под тему Omarchy.

При подключении зарядки появляются напряжение, ток и мощность на стороне батареи. Если батарея не заряжается или показания недоступны, вместо тока и мощности отображается прочерк.

Выполните команду из раздела **Install** и перейдите на пустое рабочее пространство. Для временного скрытия и повторного показа используйте `omarchy shell systemMonitor toggle`.

## License

MIT. See [LICENSE](LICENSE).
