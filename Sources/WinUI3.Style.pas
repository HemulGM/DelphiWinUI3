unit WinUI3.Style;

interface

uses
  System.UITypes, FMX.Types, FMX.Controls;

type
  TStyleColorPair = record
    Source, Target: TAlphaColor;
    constructor Create(ASource, ATarget: TAlphaColor);
  end;

  TWinUIStyleContainer = class(TStyleContainer)
  private
    FPalette: TArray<TStyleColorPair>;
    FProgressColor: TAlphaColor;
    procedure ApplyPalette(Item: TFmxObject);
  public
    // Each lookup starts with the original colors. An empty palette disables substitution.
    procedure SetPalette(const Colors: array of TStyleColorPair);
    procedure SetAccentColor(AccentColor: TAlphaColor);
    function ResolveColor(Color: TAlphaColor): TAlphaColor;
    function FindStyleResource(const AStyleLookup: string; const Clone: Boolean = False): TFmxObject; override;
  end;

// Configure the active style. Notify existing controls with TStyleChangedMessage after updating the form.
procedure ChangeStyleBookColor(StyleBook: TStyleBook; AccentColor: TAlphaColor);

implementation

uses
  System.Classes, System.SysUtils, FMX.Styles, FMX.StdCtrls, FMX.Objects, FMX.Styles.Objects,
  FMX.Graphics, FMX.Ani, FMX.Filter.Effects, FMX.Styles.Switch, HGM.ColorUtils;

const
  RGBMask = $00FFFFFF;

constructor TStyleColorPair.Create(ASource, ATarget: TAlphaColor);
begin
  Source := ASource;
  Target := ATarget;
end;

procedure TWinUIStyleContainer.SetPalette(const Colors: array of TStyleColorPair);
begin
  FProgressColor := TAlphaColorRec.Null;
  SetLength(FPalette, Length(Colors));
  for var I := 0 to High(Colors) do
    FPalette[I] := Colors[I];
end;

function TWinUIStyleContainer.ResolveColor(Color: TAlphaColor): TAlphaColor;
begin
  for var Pair in FPalette do
    if (Color and RGBMask) = (Pair.Source and RGBMask) then
      Exit((Color and $FF000000) or (Pair.Target and RGBMask));
  Result := Color;
end;

procedure TWinUIStyleContainer.SetAccentColor(AccentColor: TAlphaColor);
begin
  // On platforms with lazy loading only this top-level resource is needed.
  var Meta := inherited FindStyleResource('#resources', False);
  if Meta = nil then
    Exit;
  var Accent := Meta.FindStyleResource('color_accent', False);
  var AccentText := Meta.FindStyleResource('color_accent_text', False);
  var Theme := Meta.FindStyleResource('theme', False);
  if not ((Accent is TBrushObject) and (AccentText is TBrushObject) and (Theme is TStyleTag)) then
    Exit;

  var Base := TBrushObject(Accent).Brush.Color;
  var BaseText := TBrushObject(AccentText).Brush.Color;
  if AccentColor = TAlphaColorRec.Null then
    AccentColor := Base
  else if Theme.TagString = 'dark' then
    AccentColor := ChangeColorSat(AccentColor, 50);

  var TextColor := BaseText;
  if AccentColor <> Base then
    TextColor := DecreaseSaturation(AccentColor, 10);
  SetPalette([TStyleColorPair.Create(Base, AccentColor), TStyleColorPair.Create(BaseText, TextColor)]);
  FProgressColor := AccentColor;
end;

procedure TWinUIStyleContainer.ApplyPalette(Item: TFmxObject);

  procedure UpdateBrush(Brush: TBrush);
  begin
    Brush.Color := ResolveColor(Brush.Color);
    if Brush.Kind = TBrushKind.Gradient then
      for var I := 0 to Brush.Gradient.Points.Count - 1 do
      begin
        var Point := Brush.Gradient.Points[I];
        Point.Color := ResolveColor(Point.Color);
      end;
  end;

begin
  if Item is TShape then
  begin
    UpdateBrush(TShape(Item).Fill);
    UpdateBrush(TShape(Item).Stroke);
  end
  else if Item is TBrushObject then
    UpdateBrush(TBrushObject(Item).Brush)
  else if Item is TColorObject then
    TColorObject(Item).Color := ResolveColor(TColorObject(Item).Color)
  else if Item is TColorAnimation then
  begin
    var Animation := TColorAnimation(Item);
    Animation.StartValue := ResolveColor(Animation.StartValue);
    Animation.StopValue := ResolveColor(Animation.StopValue);
  end
  else if Item is TLabel then
  begin
    var Settings := TLabel(Item).TextSettings;
    Settings.FontColor := ResolveColor(Settings.FontColor);
  end
  else if Item is TText then
  begin
    var Settings := TText(Item).TextSettings;
    Settings.FontColor := ResolveColor(Settings.FontColor);
    if Item is TButtonStyleTextObject then
    begin
      var Button := TButtonStyleTextObject(Item);
      Button.NormalColor := ResolveColor(Button.NormalColor);
      Button.HotColor := ResolveColor(Button.HotColor);
      Button.FocusedColor := ResolveColor(Button.FocusedColor);
      Button.PressedColor := ResolveColor(Button.PressedColor);
    end
    else if Item is TActiveStyleTextObject then
    begin
      var Active := TActiveStyleTextObject(Item);
      Active.ActiveColor := ResolveColor(Active.ActiveColor);
      if Item is TTabStyleTextObject then
        TTabStyleTextObject(Item).HotColor := ResolveColor(TTabStyleTextObject(Item).HotColor);
    end;
  end
  else if Item is TSwitchObject then
  begin
    var Switch := TSwitchObject(Item);
    UpdateBrush(Switch.Fill);
    UpdateBrush(Switch.FillOn);
    UpdateBrush(Switch.Stroke);
    UpdateBrush(Switch.Thumb);
    UpdateBrush(Switch.ThumbOn);
    UpdateBrush(Switch.ThumbStroke);
  end
  else if Item is TFillRGBEffect then
    TFillRGBEffect(Item).Color := ResolveColor(TFillRGBEffect(Item).Color)
  else if (Item is TStyleObject) and (FProgressColor <> TAlphaColorRec.Null) then
  begin
    // The grid indicator references a shared gray bitmap, even in a cloned style.
    var Indicator := TStyleObject(Item);
    if (Indicator.SourceLookup = 'progresscell_bmp') and (Indicator.Source <> nil) then
    begin
      var Image := TImage.Create(Indicator);
      Image.Bitmap.SetSize(Indicator.Source.Bitmap.Width, Indicator.Source.Bitmap.Height);
      Image.Bitmap.Clear(FProgressColor);
      Indicator.Source := Image;
    end;
  end;

  for var I := 0 to Item.ChildrenCount - 1 do
    ApplyPalette(Item.Children[I]);
end;

function TWinUIStyleContainer.FindStyleResource(const AStyleLookup: string; const Clone: Boolean): TFmxObject;
begin
  Result := inherited FindStyleResource(AStyleLookup, Clone);
  if not Clone or (Result = nil) or (Length(FPalette) = 0) then
    Exit;

  // Lazy FMX containers temporarily parent a newly decoded clone to the style.
  // Detach it before recoloring so it cannot shadow the template in the style index.
  if Result.Parent = Self then
    Result.Parent := nil;
  if SameText(AStyleLookup, '#resources') then
    Exit;
  try
    ApplyPalette(Result);
  except
    Result.Free;
    raise;
  end;
end;

procedure ChangeStyleBookColor(StyleBook: TStyleBook; AccentColor: TAlphaColor);
begin
  var Style := StyleBook.Style;
  if Style is TWinUIStyleContainer then
    TWinUIStyleContainer(Style).SetAccentColor(AccentColor);
end;

initialization
  RegisterFmxClasses([TWinUIStyleContainer]);
  TStyleStreaming.SetDefaultContainerClass(TWinUIStyleContainer);

end.
