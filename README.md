WinUI3 for Delphi FMX

This repository contains a set of solutions for simulating the WinUI 3 style. A special window class, a set of dialog boxes (input request, font selection, color selection, and standard dynamic dialogs). The main element of the repository is the style for FMX. The style can be used separately by simply copying and adding the FMX.Filter.Effects module to the project.

## Runtime colors

Add `Sources` to the Delphi search path and include `WinUI3.Style` in the application before forms are created. The unit registers `TWinUIStyleContainer` as the application-wide default for indexed FMX styles. Each container keeps its own palette, initially empty. A lookup with `Clone=True` applies that palette to the copy. A lookup with `Clone=False` returns the original resource.

For an existing form using either style book from the main demo, include `System.Messaging`, `FMX.Controls` and `WinUI3.Style`. Change the accent and refresh the controls on that form with the following code.

```pascal
ChangeStyleBookColor(StyleBook, $FF3884CE);
TMessageManager.DefaultManager.SendMessage(Self,
  TStyleChangedMessage.Create(StyleBook, Self), True);
```

The accent helper reads `color_accent`, `color_accent_text` and `theme` from `#resources`. Pass `TAlphaColorRec.Null` to use the theme's original accent. Books without this metadata can still use explicit RGB replacements.

```pascal
if StyleBook.Style is TWinUIStyleContainer then
begin
  var Container := TWinUIStyleContainer(StyleBook.Style);
  Container.SetPalette([
    TStyleColorPair.Create($FF005FB8, $FF3884CE),
    TStyleColorPair.Create($FF003E92, $FF194F86)
  ]);
  TMessageManager.DefaultManager.SendMessage(Self,
    TStyleChangedMessage.Create(StyleBook, Self), True);
end;
```

Each call replaces the previous palette. The first matching source RGB wins and the original alpha is preserved. Use `Container.ResolveColor(Color)` to query a mapped color and `Container.SetPalette([])` to disable substitutions. Refresh each form sharing the book when the palette changes.

<br>
<br>

![logo](https://github.com/HemulGM/DelphiWinUI3/blob/master/Demo/Media/Screen_1.png?raw=true)

<br>
<br>

![logo](https://github.com/HemulGM/DelphiWinUI3/blob/master/Demo/Media/Screen_2.png?raw=true)

<br>
<br>

![logo](https://github.com/HemulGM/DelphiWinUI3/blob/master/Demo/Media/Screen_3.png?raw=true)

<br>
<br>

![logo](https://github.com/HemulGM/DelphiWinUI3/blob/master/Demo/Media/Screen_4.png?raw=true)
