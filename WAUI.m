// Copyright (c) 2026 AndyOldTech (andygeeked). All Rights Reserved.
#import "WAUI.h"
#import "WAModels.h"
#import <CoreText/CoreText.h>
#import <QuartzCore/QuartzCore.h>
#import <dlfcn.h>

// The supplied handset artwork (alpha mask), drawn in the current fill colour into a square of the given size.
static BOOL WADrawHandsetArt(CGFloat sz, UIColor *col) {
  static UIImage *g = nil;
  if (!g) { NSString *pp = [[NSBundle mainBundle] pathForResource:@"tab_calls" ofType:@"png"]; g = pp ? [UIImage imageWithContentsOfFile:pp] : nil; }
  if (!g) return NO;
  CGContextRef c = UIGraphicsGetCurrentContext();
  CGContextSaveGState(c);
  CGContextBeginTransparencyLayer(c, NULL);
  [g drawInRect:CGRectMake(0, 0, sz, sz)];
  CGContextSetBlendMode(c, kCGBlendModeSourceIn); [col setFill]; CGContextFillRect(c, CGRectMake(0, 0, sz, sz));
  CGContextEndTransparencyLayer(c);
  CGContextRestoreGState(c);
  return YES;
}

// Phone handset glyph, designed on a 28x28 grid (fill colour must already be set).
static void WADrawHandset(void) {
  UIBezierPath *bridge = [UIBezierPath bezierPathWithArcCenter:CGPointMake(21.5, 6.5) radius:15 startAngle:M_PI endAngle:M_PI_2 clockwise:NO];
  bridge.lineWidth = 6; bridge.lineCapStyle = kCGLineCapButt;
  [bridge stroke];
  [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(2, 2, 13.5, 9) cornerRadius:3.6] fill];     // earpiece
  [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(17, 12.5, 9, 13.5) cornerRadius:3.6] fill]; // mouthpiece
}

// Top-half gloss of the classic glossy buttons: a gradient layer that scales with the button and fades to 0 (no seam).
@interface WAGlossView : UIView
@end
@implementation WAGlossView
+ (Class)layerClass { return [CAGradientLayer class]; }
- (id)initWithFrame:(CGRect)f {
  self = [super initWithFrame:f];
  if (self) {
    CAGradientLayer *g = (CAGradientLayer *)self.layer;
    g.colors = [NSArray arrayWithObjects:(id)[[UIColor colorWithRed:1 green:1 blue:1 alpha:0.32] CGColor], (id)[[UIColor colorWithRed:1 green:1 blue:1 alpha:0.0] CGColor], nil];
    g.startPoint = CGPointMake(0.5, 0); g.endPoint = CGPointMake(0.5, 1);
    g.cornerRadius = 8; g.masksToBounds = YES;
    self.backgroundColor = [UIColor clearColor];
  }
  return self;
}
@end

// ---- Localization -------------------------------------------------------------------------------------------
// The source texts in the code are English or Italian. lang_xx.plist (xx = the iPhone language, English if unsupported)
// maps each source text to its translation; a text with no entry is shown as written.
NSString *WAT(NSString *s) {
  static NSDictionary *tbl = nil; static dispatch_once_t once;
  dispatch_once(&once, ^{
    NSArray *supported = [NSArray arrayWithObjects:@"en", @"it", @"es", @"fr", @"de", @"pt", @"ru", @"tr", nil];
    NSString *lang = @"en";
    for (NSString *p in [NSLocale preferredLanguages]) {
      NSString *c = [[[p stringByReplacingOccurrencesOfString:@"_" withString:@"-"] componentsSeparatedByString:@"-"] objectAtIndex:0];
      if ([supported containsObject:c]) { lang = c; break; }
    }
    NSString *path = [[NSBundle mainBundle] pathForResource:[@"lang_" stringByAppendingString:lang] ofType:@"plist"];
    tbl = path ? [NSDictionary dictionaryWithContentsOfFile:path] : nil;
  });
  if (!s || !tbl) return s;
  NSString *t = [tbl objectForKey:s];
  return t ? t : s;
}

@interface WALinenBackdrop : UIView
@end
@implementation WALinenBackdrop
- (id)initWithFrame:(CGRect)f { self = [super initWithFrame:f]; if (self) { self.opaque = YES; self.contentMode = UIViewContentModeRedraw; self.userInteractionEnabled = NO; } return self; }
- (void)drawRect:(CGRect)r { [WAUI drawLinenInRect:self.bounds]; }
@end

// Shapes of the tab-bar pictures on a 30x30 grid, drawn in black (they are used as alpha masks). 10 = archive box, 11 = star, 12 = pencil, 13 = camera.
static void WADrawTabShape(int w, CGContextRef c) {
  [[UIColor blackColor] setFill];
  [[UIColor blackColor] setStroke];
  if (w == 0) {          // chat bubble
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(3, 5, 24, 17) cornerRadius:6] fill];
    UIBezierPath *t = [UIBezierPath bezierPath];
    [t moveToPoint:CGPointMake(9, 20)]; [t addLineToPoint:CGPointMake(8, 27)]; [t addLineToPoint:CGPointMake(16, 20)];
    [t fill];
  } else if (w == 1) {   // contacts
    [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(10, 3, 10, 10)] fill];
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(5, 15, 20, 11) cornerRadius:5] fill];
  } else if (w == 2) {   // gear: eight trapezoid teeth around a body with a centre hole
    UIBezierPath *g = [UIBezierPath bezierPath]; int i;
    for (i = 0; i < 8; i++) {
      CGFloat a0 = i * M_PI / 4, tw = 0.20, bw = 0.31, ro = 14, ri = 10.2;
      CGPoint p1 = CGPointMake(15 + ri * cos(a0 - bw), 15 + ri * sin(a0 - bw)), p2 = CGPointMake(15 + ro * cos(a0 - tw), 15 + ro * sin(a0 - tw));
      CGPoint p3 = CGPointMake(15 + ro * cos(a0 + tw), 15 + ro * sin(a0 + tw)), p4 = CGPointMake(15 + ri * cos(a0 + bw), 15 + ri * sin(a0 + bw));
      if (i == 0) [g moveToPoint:p1]; else [g addLineToPoint:p1];
      [g addLineToPoint:p2]; [g addLineToPoint:p3]; [g addLineToPoint:p4];
      [g addArcWithCenter:CGPointMake(15, 15) radius:ri startAngle:a0 + bw endAngle:a0 + M_PI / 4 - bw clockwise:YES];
    }
    [g closePath];
    [g appendPath:[UIBezierPath bezierPathWithOvalInRect:CGRectMake(10.2, 10.2, 9.6, 9.6)]];
    g.usesEvenOddFillRule = YES; [g fill];
  } else if (w == 4) {   // calls: phone handset
    CGContextTranslateCTM(c, 1, 1);
    WADrawHandset();
  } else if (w == 5) {   // status: ring made of three arcs around a solid dot
    int i; for (i = 0; i < 3; i++) {
      CGFloat a0 = -M_PI / 2 + i * 2 * M_PI / 3 + 0.22;
      UIBezierPath *arc = [UIBezierPath bezierPathWithArcCenter:CGPointMake(15, 15) radius:11.5 startAngle:a0 endAngle:a0 + 2 * M_PI / 3 - 0.44 clockwise:YES];
      arc.lineWidth = 3; arc.lineCapStyle = kCGLineCapRound; [arc stroke];
    }
    [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(9.5, 9.5, 11, 11)] fill];
  } else if (w == 10) {  // archive box: lid and a box with a slot cut out
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(3, 5, 24, 7) cornerRadius:2] fill];
    UIBezierPath *body = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(5, 13.5, 20, 13) cornerRadius:2.5];
    [body appendPath:[UIBezierPath bezierPathWithRoundedRect:CGRectMake(11, 16.5, 8, 3.2) cornerRadius:1.6]];
    body.usesEvenOddFillRule = YES; [body fill];
  } else if (w == 11) {  // star
    UIBezierPath *st = [UIBezierPath bezierPath]; int k;
    for (k = 0; k < 10; k++) {
      CGFloat r = (k % 2 == 0) ? 13.5 : 5.6, an = -M_PI / 2 + k * M_PI / 5;
      CGPoint pt = CGPointMake(15 + r * cos(an), 15.8 + r * sin(an));
      if (k == 0) [st moveToPoint:pt]; else [st addLineToPoint:pt];
    }
    [st closePath]; [st fill];
  } else if (w == 12) {  // pencil (text status): eraser, body and a pointed tip, turned 45 degrees
    CGContextSaveGState(c); CGContextTranslateCTM(c, 15, 15); CGContextRotateCTM(c, M_PI / 4);
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(-3.4, -13, 6.8, 3.6) cornerRadius:1.2] fill];
    UIBezierPath *pb = [UIBezierPath bezierPath];
    [pb moveToPoint:CGPointMake(-3.4, -7.6)]; [pb addLineToPoint:CGPointMake(3.4, -7.6)]; [pb addLineToPoint:CGPointMake(3.4, 6)];
    [pb addLineToPoint:CGPointMake(0, 13)]; [pb addLineToPoint:CGPointMake(-3.4, 6)]; [pb closePath]; [pb fill];
    CGContextRestoreGState(c);
  } else if (w == 13) {  // camera (photo status): body with a lens ring cut out and a small hump on top
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(10, 5.5, 10, 5) cornerRadius:1.6] fill];
    UIBezierPath *cb = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(3, 9, 24, 17) cornerRadius:3.2];
    [cb appendPath:[UIBezierPath bezierPathWithOvalInRect:CGRectMake(9.6, 12.6, 10.8, 10.8)]];
    cb.usesEvenOddFillRule = YES; [cb fill];
    [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(12.2, 15.2, 5.6, 5.6)] fill];
  } else {               // profile: person inside a ring
    UIBezierPath *ring = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(3, 3, 24, 24)];
    ring.lineWidth = 2.2; [ring stroke];
    [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(10.5, 7.5, 9, 9)] fill];
    CGContextSaveGState(c); [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(5, 5, 20, 20)] addClip];
    [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(6.5, 18, 17, 14)] fill];
    CGContextRestoreGState(c);
  }
}

@implementation WAUI

+ (NSArray *)navColorNames { return [NSArray arrayWithObjects:WAT(@"Nero"), WAT(@"Blu classico"), WAT(@"Verde"), WAT(@"Viola"), WAT(@"Rosso"), WAT(@"Grigio"), nil]; }
+ (void)darkOverscrollFor:(UITableView *)tv {
  if ([self flatTheme]) { tv.backgroundView = nil; tv.backgroundColor = (tv.style == UITableViewStyleGrouped) ? [self flatBackground] : [self flatCell]; tv.separatorColor = [self flatLine]; return; }
  UIView *v = [[UIView alloc] initWithFrame:CGRectMake(0, -1200, tv.bounds.size.width, 1200)];
  v.autoresizingMask = UIViewAutoresizingFlexibleWidth; v.backgroundColor = [UIColor colorWithWhite:0.16f alpha:1]; v.userInteractionEnabled = NO;
  [tv insertSubview:v atIndex:0];
}
#pragma mark - iOS 7 flat theme (optional)

+ (BOOL)flatTheme { return [[NSUserDefaults standardUserDefaults] boolForKey:@"wa_flat"]; }
+ (BOOL)darkTheme { return [self flatTheme] && [[NSUserDefaults standardUserDefaults] boolForKey:@"wa_dark"]; }
+ (int)themeMode { return [self flatTheme] ? ([self darkTheme] ? 2 : 1) : 0; }                   // 0 = iOS 6, 1 = iOS 7 light, 2 = iOS 7 dark
+ (void)setThemeMode:(int)m {
  NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
  [d setBool:(m > 0) forKey:@"wa_flat"]; [d setBool:(m == 2) forKey:@"wa_dark"]; [d synchronize];      // read when the app starts: applied after a restart
}
+ (UIColor *)flatBlue { return [self darkTheme] ? WA_RGB(10, 132, 255) : WA_RGB(0, 122, 255); }
+ (UIColor *)flatBackground { return [self darkTheme] ? WA_RGB(16, 16, 18) : WA_RGB(239, 239, 244); }    // page behind grouped lists, empty panes
+ (UIColor *)flatBar { return [self darkTheme] ? WA_RGB(30, 30, 32) : WA_RGB(247, 247, 247); }          // navigation / tab / input bars
+ (UIColor *)flatCell { return [self darkTheme] ? WA_RGB(28, 28, 30) : [UIColor whiteColor]; }          // rows and cards
+ (UIColor *)flatText { return [self darkTheme] ? [UIColor whiteColor] : [UIColor blackColor]; }
+ (UIColor *)flatSub { return WA_RGB(142, 142, 147); }
+ (UIColor *)flatSelected { return [self darkTheme] ? WA_RGB(58, 58, 62) : WA_RGB(217, 217, 217); }
+ (UIColor *)flatField { return [self darkTheme] ? WA_RGB(46, 46, 50) : WA_RGB(227, 227, 232); }       // search field
+ (UIColor *)flatChatBg { return [self darkTheme] ? WA_RGB(12, 12, 14) : WA_RGB(236, 236, 241); }      // chat background (no doodles)
+ (UIColor *)flatLine { return [self darkTheme] ? WA_RGB(60, 60, 64) : WA_RGB(200, 199, 204); }

static UIImage *WAFlatImage(CGSize sz, CGFloat lineAtBottom, CGFloat lineAtTop, UIColor *fill) {   // solid colour with a hairline at the bottom/top
  CGFloat sc = [UIScreen mainScreen].scale; if (sc < 1) sc = 1;
  UIGraphicsBeginImageContextWithOptions(sz, NO, sc);
  CGContextRef c = UIGraphicsGetCurrentContext();
  [fill setFill]; CGContextFillRect(c, CGRectMake(0, 0, sz.width, sz.height));
  [[WAUI flatLine] setFill];
  if (lineAtBottom > 0) CGContextFillRect(c, CGRectMake(0, sz.height - lineAtBottom, sz.width, lineAtBottom));
  if (lineAtTop > 0) CGContextFillRect(c, CGRectMake(0, 0, sz.width, lineAtTop));
  UIImage *im = UIGraphicsGetImageFromCurrentImageContext(); UIGraphicsEndImageContext();
  return im;
}
static UIImage *WAFlatNavImage(void) {
  static UIImage *i = nil; if (i) return i;
  CGFloat hl = 1.0f / MAX(1, [UIScreen mainScreen].scale);
  i = [WAFlatImage(CGSizeMake(4, 44), hl, 0, [WAUI flatBar]) resizableImageWithCapInsets:UIEdgeInsetsMake(20, 1, 6, 1)];
  return i;
}
static UIImage *WAFlatTabImage(void) {
  static UIImage *i = nil; if (i) return i;
  CGFloat hl = 1.0f / MAX(1, [UIScreen mainScreen].scale);
  i = [WAFlatImage(CGSizeMake(4, 49), 0, hl, [WAUI flatBar]) resizableImageWithCapInsets:UIEdgeInsetsMake(6, 1, 20, 1)];
  return i;
}
static UIImage *WAFlatClearImage(void) {
  static UIImage *i = nil; if (i) return i;
  UIGraphicsBeginImageContextWithOptions(CGSizeMake(4, 4), NO, 0);
  i = [UIGraphicsGetImageFromCurrentImageContext() resizableImageWithCapInsets:UIEdgeInsetsZero]; UIGraphicsEndImageContext();
  return i;
}
static UIImage *WAFlatBackImage(void) {      // blue chevron on the left, the rest stretches under the title
  static UIImage *i = nil; if (i) return i;
  UIGraphicsBeginImageContextWithOptions(CGSizeMake(26, 44), NO, 0);
  UIBezierPath *p = [UIBezierPath bezierPath];
  [p moveToPoint:CGPointMake(13, 12)]; [p addLineToPoint:CGPointMake(4, 22)]; [p addLineToPoint:CGPointMake(13, 32)];
  p.lineWidth = 2.6f; p.lineCapStyle = kCGLineCapRound; p.lineJoinStyle = kCGLineJoinRound;
  [[WAUI flatBlue] setStroke]; [p stroke];
  UIImage *r = UIGraphicsGetImageFromCurrentImageContext(); UIGraphicsEndImageContext();
  i = [r resizableImageWithCapInsets:UIEdgeInsetsMake(0, 18, 0, 7)];
  return i;
}
static NSString *WAAttrKey(const char *sym, NSString *fallback) {              // the real UITextAttribute* constants, read from UIKit itself (a typed-in string is not always accepted)
  NSString *const *p = (NSString *const *)dlsym(RTLD_DEFAULT, sym);
  return (p && *p) ? *p : fallback;
}
static NSDictionary *WAFlatAttrsFor(UIColor *col, UIFont *f) {                       // iOS 7+: NSAttributedString keys; iOS 6: the UITextAttribute keys only
  if ([[[UIDevice currentDevice] systemVersion] floatValue] >= 7.0f) return [NSDictionary dictionaryWithObjectsAndKeys:col, @"NSColor", f, @"NSFont", nil];
  return [NSDictionary dictionaryWithObjectsAndKeys:col, WAAttrKey("UITextAttributeTextColor", @"UITextAttributeTextColor"), f, WAAttrKey("UITextAttributeFont", @"UITextAttributeFont"),
          [UIColor clearColor], WAAttrKey("UITextAttributeTextShadowColor", @"UITextAttributeTextShadowColor"),
          [NSValue valueWithUIOffset:UIOffsetZero], WAAttrKey("UITextAttributeTextShadowOffset", @"UITextAttributeTextShadowOffset"), nil];
}
static NSDictionary *WAFlatTitleAttrs(void) { return WAFlatAttrsFor([WAUI flatText], [UIFont boldSystemFontOfSize:17]); }
static NSDictionary *WAFlatButtonAttrs(CGFloat alpha) { return WAFlatAttrsFor([[WAUI flatBlue] colorWithAlphaComponent:alpha], [UIFont systemFontOfSize:17]); }

+ (void)styleNavBar:(UINavigationBar *)nb {
  if (!nb || ![self flatTheme]) return;
  [nb setBackgroundImage:WAFlatNavImage() forBarMetrics:UIBarMetricsDefault];
  if ([nb respondsToSelector:@selector(setShadowImage:)]) nb.shadowImage = WAFlatClearImage();
  [nb setTitleTextAttributes:WAFlatTitleAttrs()];
  nb.tintColor = [self flatBar];
}
+ (void)styleTabBar:(UITabBar *)tb {
  if (!tb || ![self flatTheme]) return;
  [tb setBackgroundImage:WAFlatTabImage()];
  [tb setSelectionIndicatorImage:WAFlatClearImage()];
  if ([tb respondsToSelector:@selector(setSelectedImageTintColor:)]) [tb setSelectedImageTintColor:[self flatBlue]];
  if ([tb respondsToSelector:@selector(setShadowImage:)]) tb.shadowImage = WAFlatClearImage();
}
+ (void)applyFlatAppearance {
  if (![self flatTheme]) return;
  UINavigationBar *nb = [UINavigationBar appearance];
  [nb setBackgroundImage:WAFlatNavImage() forBarMetrics:UIBarMetricsDefault];
  [nb setTitleTextAttributes:WAFlatTitleAttrs()];
  nb.tintColor = [self flatBar];
  UIBarButtonItem *bi = [UIBarButtonItem appearance];
  UIImage *clr = WAFlatClearImage();
  [bi setBackgroundImage:clr forState:UIControlStateNormal barMetrics:UIBarMetricsDefault];
  [bi setBackgroundImage:clr forState:UIControlStateHighlighted barMetrics:UIBarMetricsDefault];
  [bi setBackButtonBackgroundImage:WAFlatBackImage() forState:UIControlStateNormal barMetrics:UIBarMetricsDefault];
  [bi setBackButtonBackgroundImage:WAFlatBackImage() forState:UIControlStateHighlighted barMetrics:UIBarMetricsDefault];
  [bi setBackButtonTitlePositionAdjustment:UIOffsetMake(2, 0) forBarMetrics:UIBarMetricsDefault];
  [bi setTitleTextAttributes:WAFlatButtonAttrs(1.0f) forState:UIControlStateNormal];
  [bi setTitleTextAttributes:WAFlatButtonAttrs(0.35f) forState:UIControlStateHighlighted];
  UIToolbar *tb = [UIToolbar appearance];
  [tb setBackgroundImage:WAFlatTabImage() forToolbarPosition:UIToolbarPositionAny barMetrics:UIBarMetricsDefault];
  UITabBar *tab = [UITabBar appearance];
  [tab setBackgroundImage:WAFlatTabImage()];
  [tab setSelectionIndicatorImage:WAFlatClearImage()];
  [tab setSelectedImageTintColor:[self flatBlue]];
  [[UISearchBar appearance] setTintColor:[self flatBar]];
  [[UIApplication sharedApplication] setStatusBarStyle:[self darkTheme] ? UIStatusBarStyleBlackOpaque : UIStatusBarStyleDefault];
}
+ (void)setFlatTheme:(BOOL)on {
  [[NSUserDefaults standardUserDefaults] setBool:on forKey:@"wa_flat"]; [[NSUserDefaults standardUserDefaults] synchronize];   // the theme is read when the app starts: it is applied after a restart
}
+ (UIBarButtonItem *)flatIconItem:(int)kind target:(id)t action:(SEL)a {
  if (![self flatTheme]) return [[UIBarButtonItem alloc] initWithBarButtonSystemItem:(kind == 0 ? UIBarButtonSystemItemCompose : UIBarButtonSystemItemRefresh) target:t action:a];
  UIGraphicsBeginImageContextWithOptions(CGSizeMake(28, 28), NO, 0);
  UIBezierPath *p = [UIBezierPath bezierPath]; p.lineWidth = 1.8f; p.lineCapStyle = kCGLineCapRound; [[self flatBlue] setStroke];
  if (kind == 0) {                                  // compose: square with a pencil
    UIBezierPath *sq = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(4, 7, 15, 16) cornerRadius:3]; sq.lineWidth = 1.8f; [sq stroke];
    [p moveToPoint:CGPointMake(12, 17)]; [p addLineToPoint:CGPointMake(23, 5)]; [p stroke];
  } else {                                          // refresh: open circle with an arrow head
    [p addArcWithCenter:CGPointMake(14, 14) radius:8 startAngle:(CGFloat)(-M_PI * 0.3) endAngle:(CGFloat)(M_PI * 1.45) clockwise:YES]; [p stroke];
    UIBezierPath *h = [UIBezierPath bezierPath]; h.lineWidth = 1.8f; h.lineCapStyle = kCGLineCapRound;
    [h moveToPoint:CGPointMake(19, 4)]; [h addLineToPoint:CGPointMake(21.5f, 8.5f)]; [h addLineToPoint:CGPointMake(16.5f, 9)]; [h stroke];
  }
  UIImage *im = UIGraphicsGetImageFromCurrentImageContext(); UIGraphicsEndImageContext();
  return [[UIBarButtonItem alloc] initWithImage:im style:UIBarButtonItemStylePlain target:t action:a];
}


static UIImage *WAFlatSolid(UIColor *col, CGSize sz) {
  UIGraphicsBeginImageContextWithOptions(sz, NO, 0);
  [col setFill]; CGContextFillRect(UIGraphicsGetCurrentContext(), CGRectMake(0, 0, sz.width, sz.height));
  UIImage *im = UIGraphicsGetImageFromCurrentImageContext(); UIGraphicsEndImageContext();
  return im;
}
static NSDictionary *WAFlatAttrs(UIColor *col, CGFloat size, BOOL bold) {
  return WAFlatAttrsFor(col, bold ? [UIFont boldSystemFontOfSize:size] : [UIFont systemFontOfSize:size]);
}
+ (UIImage *)flatTinted:(UIImage *)mask color:(UIColor *)col {
  if (!mask) return nil;
  CGSize sz = mask.size;
  UIGraphicsBeginImageContextWithOptions(sz, NO, mask.scale);
  CGContextRef c = UIGraphicsGetCurrentContext();
  [mask drawInRect:CGRectMake(0, 0, sz.width, sz.height)];
  CGContextSetBlendMode(c, kCGBlendModeSourceIn);
  [col setFill]; CGContextFillRect(c, CGRectMake(0, 0, sz.width, sz.height));
  UIImage *r = UIGraphicsGetImageFromCurrentImageContext(); UIGraphicsEndImageContext();
  return r;
}
// iOS 7 line icons on the same 30x30 grid as the tab-bar pictures: thin outline when not selected, solid when selected. Black alpha masks.
static UIBezierPath *WAFlatGear(void) {
  UIBezierPath *g = [UIBezierPath bezierPath]; int i;
  for (i = 0; i < 8; i++) {
    CGFloat a0 = i * M_PI / 4, tw = 0.20, bw = 0.31, ro = 13.4, ri = 10.2;
    CGPoint p1 = CGPointMake(15 + ri * cos(a0 - bw), 15 + ri * sin(a0 - bw)), p2 = CGPointMake(15 + ro * cos(a0 - tw), 15 + ro * sin(a0 - tw));
    CGPoint p3 = CGPointMake(15 + ro * cos(a0 + tw), 15 + ro * sin(a0 + tw)), p4 = CGPointMake(15 + ri * cos(a0 + bw), 15 + ri * sin(a0 + bw));
    if (i == 0) [g moveToPoint:p1]; else [g addLineToPoint:p1];
    [g addLineToPoint:p2]; [g addLineToPoint:p3]; [g addLineToPoint:p4];
    [g addArcWithCenter:CGPointMake(15, 15) radius:ri startAngle:a0 + bw endAngle:a0 + M_PI / 4 - bw clockwise:YES];
  }
  [g closePath];
  [g appendPath:[UIBezierPath bezierPathWithOvalInRect:CGRectMake(10.6, 10.6, 8.8, 8.8)]];
  g.usesEvenOddFillRule = YES; g.lineJoinStyle = kCGLineJoinRound;
  return g;
}
+ (UIImage *)flatIconMask:(int)w filled:(BOOL)f {
  static NSMutableDictionary *cache = nil; if (!cache) cache = [NSMutableDictionary dictionary];
  NSString *key = [NSString stringWithFormat:@"%d-%d", w, f ? 1 : 0];
  UIImage *hit = [cache objectForKey:key]; if (hit) return hit;
  UIGraphicsBeginImageContextWithOptions(CGSizeMake(30, 30), NO, 0);
  CGContextRef c = UIGraphicsGetCurrentContext();
  [[UIColor blackColor] setFill]; [[UIColor blackColor] setStroke];
  const CGFloat lw = 1.7f;
  if (w == 0) {                                                       // chat bubble with a small tail, one closed outline
    UIBezierPath *b = [UIBezierPath bezierPath];
    [b moveToPoint:CGPointMake(11.1, 4.6)]; [b addLineToPoint:CGPointMake(18.9, 4.6)];
    [b addArcWithCenter:CGPointMake(18.9, 12.1) radius:7.5 startAngle:-M_PI_2 endAngle:0 clockwise:YES];
    [b addLineToPoint:CGPointMake(26.4, 14.1)];
    [b addArcWithCenter:CGPointMake(18.9, 14.1) radius:7.5 startAngle:0 endAngle:M_PI_2 clockwise:YES];
    [b addLineToPoint:CGPointMake(17, 21.6)]; [b addLineToPoint:CGPointMake(9, 27)]; [b addLineToPoint:CGPointMake(11.1, 21.6)];
    [b addArcWithCenter:CGPointMake(11.1, 14.1) radius:7.5 startAngle:M_PI_2 endAngle:M_PI clockwise:YES];
    [b addLineToPoint:CGPointMake(3.6, 12.1)];
    [b addArcWithCenter:CGPointMake(11.1, 12.1) radius:7.5 startAngle:M_PI endAngle:M_PI * 1.5 clockwise:YES];
    [b closePath];
    if (f) [b fill]; else { b.lineWidth = lw; b.lineJoinStyle = kCGLineJoinRound; [b stroke]; }
  } else if (w == 5) {                                                // status: ring of three arcs around a dot
    int i; for (i = 0; i < 3; i++) {
      CGFloat a0 = -M_PI / 2 + i * 2 * M_PI / 3 + 0.26;
      UIBezierPath *arc = [UIBezierPath bezierPathWithArcCenter:CGPointMake(15, 15) radius:11.6 startAngle:a0 endAngle:a0 + 2 * M_PI / 3 - 0.52 clockwise:YES];
      arc.lineWidth = f ? 2.6 : lw; arc.lineCapStyle = kCGLineCapRound; [arc stroke];
    }
    UIBezierPath *d = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(9.6, 9.6, 10.8, 10.8)];
    if (f) [d fill]; else { d.lineWidth = lw; [d stroke]; }
  } else if (w == 4) {                                                // calls: handset, one closed outline
    UIBezierPath *h = [UIBezierPath bezierPath];
    [h moveToPoint:CGPointMake(5.6, 2.6)]; [h addLineToPoint:CGPointMake(11.4, 2.6)];
    [h addQuadCurveToPoint:CGPointMake(13.2, 4.4) controlPoint:CGPointMake(13.2, 2.6)]; [h addLineToPoint:CGPointMake(13.2, 8.2)];
    [h addQuadCurveToPoint:CGPointMake(11.6, 10.4) controlPoint:CGPointMake(13.2, 10)];
    [h addCurveToPoint:CGPointMake(19.6, 17.2) controlPoint1:CGPointMake(12.4, 13.6) controlPoint2:CGPointMake(16, 16.6)];
    [h addQuadCurveToPoint:CGPointMake(22.6, 17) controlPoint:CGPointMake(21.4, 17)]; [h addLineToPoint:CGPointMake(25.2, 17)];
    [h addQuadCurveToPoint:CGPointMake(27.4, 19.2) controlPoint:CGPointMake(27.4, 17)]; [h addLineToPoint:CGPointMake(27.4, 24.6)];
    [h addQuadCurveToPoint:CGPointMake(24.6, 27.4) controlPoint:CGPointMake(27.4, 27.4)]; [h addLineToPoint:CGPointMake(22, 27.4)];
    [h addCurveToPoint:CGPointMake(2.6, 7) controlPoint1:CGPointMake(10, 27.4) controlPoint2:CGPointMake(2.6, 18)];
    [h addLineToPoint:CGPointMake(2.6, 5.6)]; [h addQuadCurveToPoint:CGPointMake(5.6, 2.6) controlPoint:CGPointMake(2.6, 2.6)];
    [h closePath];
    if (f) [h fill]; else { h.lineWidth = lw; h.lineJoinStyle = kCGLineJoinRound; [h stroke]; }
  } else if (w == 2) {                                                // settings: gear
    UIBezierPath *g = WAFlatGear();
    if (f) [g fill]; else { g.lineWidth = lw; [g stroke]; }
  } else if (w == 3) {                                                // profile: head and shoulders
    UIBezierPath *h = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(10, 3.8, 10, 10)];
    UIBezierPath *s = [UIBezierPath bezierPath]; [s moveToPoint:CGPointMake(4.6, 26.4)]; [s addCurveToPoint:CGPointMake(25.4, 26.4) controlPoint1:CGPointMake(4.6, 11.6) controlPoint2:CGPointMake(25.4, 11.6)]; [s closePath];
    if (f) { [h fill]; [s fill]; } else { h.lineWidth = lw; s.lineWidth = lw; s.lineJoinStyle = kCGLineJoinRound; [h stroke]; [s stroke]; }
  } else if (w == 10) {                                               // archive box
    UIBezierPath *lid = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(3.6, 5.6, 22.8, 6.6) cornerRadius:2.2];
    UIBezierPath *body = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(5.6, 12.6, 18.8, 13.6) cornerRadius:2.6];
    UIBezierPath *slot = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(11, 16.4, 8, 3.2) cornerRadius:1.6];
    if (f) { [lid fill]; [body appendPath:slot]; body.usesEvenOddFillRule = YES; [body fill]; }
    else { lid.lineWidth = lw; body.lineWidth = lw; slot.lineWidth = lw; [lid stroke]; [body stroke]; [slot stroke]; }
  } else if (w == 11) {                                               // star
    UIBezierPath *st = [UIBezierPath bezierPath]; int k;
    for (k = 0; k < 10; k++) { CGFloat r = (k % 2 == 0) ? 13.2 : 5.9, an = -M_PI / 2 + k * M_PI / 5; CGPoint p = CGPointMake(15 + r * cos(an), 15.8 + r * sin(an)); if (k == 0) [st moveToPoint:p]; else [st addLineToPoint:p]; }
    [st closePath]; st.lineJoinStyle = kCGLineJoinRound;
    if (f) [st fill]; else { st.lineWidth = lw; [st stroke]; }
  } else WADrawTabShape(w, c);
  UIImage *im = UIGraphicsGetImageFromCurrentImageContext(); UIGraphicsEndImageContext();
  [cache setObject:im forKey:key];
  return im;
}
+ (void)styleTabItem:(UITabBarItem *)it icon:(int)w {
  if (!it || ![self flatTheme]) return;
  UIImage *off = [self flatTinted:[self flatIconMask:w filled:NO] color:WA_RGB(142, 142, 147)], *on = [self flatTinted:[self flatIconMask:w filled:YES] color:[self flatBlue]];
  if (off && on && [it respondsToSelector:@selector(setFinishedSelectedImage:withFinishedUnselectedImage:)]) [it setFinishedSelectedImage:on withFinishedUnselectedImage:off];
  if ([it respondsToSelector:@selector(setTitleTextAttributes:forState:)]) {
    [it setTitleTextAttributes:WAFlatAttrs(WA_RGB(142, 142, 147), 10, NO) forState:UIControlStateNormal];
    [it setTitleTextAttributes:WAFlatAttrs([self flatBlue], 10, NO) forState:UIControlStateSelected];
  }
}
+ (void)styleSegmented:(UISegmentedControl *)sg {
  if (!sg || ![self flatTheme]) return;
  UIColor *b = [self flatBlue];
  UIImage *off = WAFlatSolid([self flatBar], CGSizeMake(4, 28)), *on = WAFlatSolid(b, CGSizeMake(4, 28)), *dv = WAFlatSolid(b, CGSizeMake(1, 28));
  [sg setBackgroundImage:off forState:UIControlStateNormal barMetrics:UIBarMetricsDefault];
  [sg setBackgroundImage:on forState:UIControlStateSelected barMetrics:UIBarMetricsDefault];
  [sg setBackgroundImage:on forState:UIControlStateHighlighted barMetrics:UIBarMetricsDefault];
  [sg setDividerImage:dv forLeftSegmentState:UIControlStateNormal rightSegmentState:UIControlStateNormal barMetrics:UIBarMetricsDefault];
  [sg setDividerImage:dv forLeftSegmentState:UIControlStateSelected rightSegmentState:UIControlStateNormal barMetrics:UIBarMetricsDefault];
  [sg setDividerImage:dv forLeftSegmentState:UIControlStateNormal rightSegmentState:UIControlStateSelected barMetrics:UIBarMetricsDefault];
  [sg setTitleTextAttributes:WAFlatAttrs(b, 13, NO) forState:UIControlStateNormal];
  [sg setTitleTextAttributes:WAFlatAttrs([UIColor whiteColor], 13, NO) forState:UIControlStateSelected];
  sg.layer.cornerRadius = 6; sg.layer.borderWidth = 1; sg.layer.borderColor = [b CGColor]; sg.layer.masksToBounds = YES;
}
+ (void)styleSearchBar:(UISearchBar *)sb {
  if (!sb || ![self flatTheme]) return;
  if ([sb respondsToSelector:@selector(setBackgroundImage:)]) sb.backgroundImage = WAFlatSolid([self flatBar], CGSizeMake(4, 44));
  UIGraphicsBeginImageContextWithOptions(CGSizeMake(28, 28), NO, 0);
  [[self flatField] setFill]; [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, 28, 28) cornerRadius:7] fill];
  UIImage *fld = [UIGraphicsGetImageFromCurrentImageContext() resizableImageWithCapInsets:UIEdgeInsetsMake(10, 10, 10, 10)]; UIGraphicsEndImageContext();
  if ([sb respondsToSelector:@selector(setSearchFieldBackgroundImage:forState:)]) [sb setSearchFieldBackgroundImage:fld forState:UIControlStateNormal];
  for (UIView *v in sb.subviews) if ([v isKindOfClass:[UITextField class]]) { ((UITextField *)v).textColor = [self flatText]; ((UITextField *)v).keyboardAppearance = [self darkTheme] ? UIKeyboardAppearanceAlert : UIKeyboardAppearanceDefault; }
}
// Flat chat-bar pieces: kind 0 = attach (plus in a circle), 1 = sticker, 2 = microphone, 3 = send
+ (UIImage *)flatBarGlyph:(int)kind {
  static UIImage *cache[4];
  if (kind < 0 || kind > 3) return nil;
  if (cache[kind]) return cache[kind];
  CGSize sz = (kind == 3) ? CGSizeMake(44, 30) : CGSizeMake(32, 32);
  UIGraphicsBeginImageContextWithOptions(sz, NO, 0);
  CGContextRef c = UIGraphicsGetCurrentContext();
  UIColor *gray = WA_RGB(142, 142, 147), *blue = [self flatBlue];
  if (kind == 0) {
    [gray setStroke]; UIBezierPath *o = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(4, 4, 24, 24)]; o.lineWidth = 1.5f; [o stroke];
    UIBezierPath *p = [UIBezierPath bezierPath]; p.lineWidth = 1.8f; p.lineCapStyle = kCGLineCapRound;
    [p moveToPoint:CGPointMake(16, 10)]; [p addLineToPoint:CGPointMake(16, 22)]; [p moveToPoint:CGPointMake(10, 16)]; [p addLineToPoint:CGPointMake(22, 16)]; [p stroke];
  } else if (kind == 1) {
    [gray setStroke]; UIBezierPath *s = [UIBezierPath bezierPath]; s.lineWidth = 1.5f; s.lineJoinStyle = kCGLineJoinRound;
    [s moveToPoint:CGPointMake(10, 6)]; [s addLineToPoint:CGPointMake(22, 6)]; [s addQuadCurveToPoint:CGPointMake(26, 10) controlPoint:CGPointMake(26, 6)];
    [s addLineToPoint:CGPointMake(26, 18)]; [s addLineToPoint:CGPointMake(18, 26)]; [s addLineToPoint:CGPointMake(10, 26)];
    [s addQuadCurveToPoint:CGPointMake(6, 22) controlPoint:CGPointMake(6, 26)]; [s addLineToPoint:CGPointMake(6, 10)]; [s addQuadCurveToPoint:CGPointMake(10, 6) controlPoint:CGPointMake(6, 6)];
    [s closePath]; [s stroke];
    UIBezierPath *f = [UIBezierPath bezierPath]; f.lineWidth = 1.5f; [f moveToPoint:CGPointMake(26, 18)]; [f addLineToPoint:CGPointMake(18, 18)]; [f addLineToPoint:CGPointMake(18, 26)]; [f stroke];
    [gray setFill]; [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(11, 11.5, 2.6f, 3)] fill]; [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(18, 11.5, 2.6f, 3)] fill];
  } else if (kind == 2) {
    [gray setStroke]; [gray setFill];
    UIBezierPath *m = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(12, 5, 8, 14) cornerRadius:4]; m.lineWidth = 1.6f; [m stroke];
    UIBezierPath *u = [UIBezierPath bezierPathWithArcCenter:CGPointMake(16, 14) radius:7.5f startAngle:0 endAngle:(CGFloat)M_PI clockwise:YES]; u.lineWidth = 1.6f; [u stroke];
    CGContextFillRect(c, CGRectMake(15.2f, 21.5f, 1.6f, 4)); CGContextFillRect(c, CGRectMake(11, 25.5f, 10, 1.6f));
  } else {
    [blue setFill]; [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(8, 0, 30, 30)] fill];
    [[UIColor whiteColor] setStroke]; UIBezierPath *a = [UIBezierPath bezierPath]; a.lineWidth = 2.2f; a.lineCapStyle = kCGLineCapRound; a.lineJoinStyle = kCGLineJoinRound;
    [a moveToPoint:CGPointMake(23, 22)]; [a addLineToPoint:CGPointMake(23, 9)]; [a moveToPoint:CGPointMake(17.5f, 14.5f)]; [a addLineToPoint:CGPointMake(23, 9)]; [a addLineToPoint:CGPointMake(28.5f, 14.5f)]; [a stroke];
  }
  cache[kind] = UIGraphicsGetImageFromCurrentImageContext(); UIGraphicsEndImageContext();
  return cache[kind];
}

+ (UIColor *)navTint {
  static const int rgb[6][3] = {{22, 22, 24}, {109, 132, 162}, {44, 120, 70}, {104, 78, 140}, {160, 48, 48}, {92, 96, 104}};
  NSNumber *n = [[NSUserDefaults standardUserDefaults] objectForKey:@"wa_navcolor"];
  int i = n ? [n intValue] : 0; if (i < 0 || i > 5) i = 0;
  return WA_RGB(rgb[i][0], rgb[i][1], rgb[i][2]);
}

static void ThemeWalk(UIViewController *vc, UIColor *tint, int depth) {
  if (!vc || depth > 8) return;
  if ([vc isKindOfClass:[UINavigationController class]]) { UINavigationController *n = (UINavigationController *)vc; if ([WAUI flatTheme]) [WAUI styleNavBar:n.navigationBar]; else n.navigationBar.tintColor = tint; for (UIViewController *c in n.viewControllers) ThemeWalk(c, tint, depth + 1); }
  if ([vc isKindOfClass:[UITabBarController class]]) { if ([WAUI flatTheme]) [WAUI styleTabBar:((UITabBarController *)vc).tabBar]; for (UIViewController *c in ((UITabBarController *)vc).viewControllers) ThemeWalk(c, tint, depth + 1); }
  if ([vc isKindOfClass:[UISplitViewController class]]) for (UIViewController *c in ((UISplitViewController *)vc).viewControllers) ThemeWalk(c, tint, depth + 1);
  if (vc.presentedViewController) ThemeWalk(vc.presentedViewController, tint, depth + 1);
}
+ (void)applyThemeEverywhere {
  UIColor *tint = [self navTint];
  if (![self flatTheme]) [[UINavigationBar appearance] setTintColor:tint];
  for (UIWindow *w in [UIApplication sharedApplication].windows) ThemeWalk(w.rootViewController, tint, 0);
  [[NSNotificationCenter defaultCenter] postNotificationName:@"WAThemeChanged" object:nil];
}

+ (UIColor *)patternBase:(UIColor *)base stripeAlpha:(CGFloat)a stripeWhite:(BOOL)white {
  UIGraphicsBeginImageContextWithOptions(CGSizeMake(4, 4), YES, 0);
  CGContextRef c = UIGraphicsGetCurrentContext();
  [base setFill];
  CGContextFillRect(c, CGRectMake(0, 0, 4, 4));
  [[UIColor colorWithRed:white ? 1 : 0 green:white ? 1 : 0 blue:white ? 1 : 0 alpha:a] setFill];
  CGContextFillRect(c, CGRectMake(0, 0, 4, 1));
  CGContextFillRect(c, CGRectMake(0, 0, 1, 4));
  UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
  UIGraphicsEndImageContext();
  return [UIColor colorWithPatternImage:img];
}

+ (UIColor *)linen {
  if ([self flatTheme]) return [self flatBackground];
  static UIColor *c = nil; static dispatch_once_t once;
  dispatch_once(&once, ^{ c = [self patternBase:WA_RGB(217, 213, 205) stripeAlpha:0.07 stripeWhite:NO]; });
  return c;
}
+ (UIColor *)linenTile {
  static UIColor *c = nil; static dispatch_once_t once;
  dispatch_once(&once, ^{
    NSString *pp = [[NSBundle mainBundle] pathForResource:@"bg_linen_tile" ofType:@"png"];
    UIImage *img = pp ? [UIImage imageWithContentsOfFile:pp] : nil;
    if (img && img.CGImage) { UIImage *sc = [UIImage imageWithCGImage:img.CGImage scale:[UIScreen mainScreen].scale orientation:UIImageOrientationUp]; c = [UIColor colorWithPatternImage:sc]; }
  });
  return c;
}
+ (void)drawLinenInRect:(CGRect)b {
  CGContextRef c = UIGraphicsGetCurrentContext();
  if ([self flatTheme]) { [[self flatBackground] setFill]; CGContextFillRect(c, b); return; }
  UIColor *t = [self linenTile];
  [(t ? t : WA_RGB(52, 55, 61)) setFill]; CGContextFillRect(c, b);
  CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
  CGFloat comps[12] = {0, 0, 0, 0.0,  0, 0, 0, 0.04,  0, 0, 0, 0.34}; CGFloat locs[3] = {0, 0.5, 1};
  CGGradientRef g = CGGradientCreateWithColorComponents(cs, comps, locs, 3);
  CGPoint ctr = CGPointMake(CGRectGetMidX(b), CGRectGetMidY(b) - b.size.height * 0.04f);
  CGContextSaveGState(c); CGContextClipToRect(c, b);
  CGContextDrawRadialGradient(c, g, ctr, 0, ctr, sqrtf(b.size.width * b.size.width + b.size.height * b.size.height) * 0.55f, kCGGradientDrawsAfterEndLocation);
  CGContextRestoreGState(c);
  CGGradientRelease(g); CGColorSpaceRelease(cs);
}
+ (UIView *)linenBackdropWithFrame:(CGRect)f {
  WALinenBackdrop *v = [[WALinenBackdrop alloc] initWithFrame:f];
  v.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
  return v;
}

+ (void)drawMetalBezelInRect:(CGRect)o width:(CGFloat)w radius:(CGFloat)rad {
  CGContextRef c = UIGraphicsGetCurrentContext();
  CGRect inn = CGRectInset(o, w, w);
  UIBezierPath *ib = [UIBezierPath bezierPathWithRoundedRect:inn cornerRadius:MAX(1, rad - w)];
  UIBezierPath *ring = [UIBezierPath bezierPathWithRoundedRect:o cornerRadius:rad];
  [ring appendPath:[UIBezierPath bezierPathWithRoundedRect:inn cornerRadius:MAX(1, rad - w)]];
  ring.usesEvenOddFillRule = YES;
  CGContextSaveGState(c);
  [ring addClip];
  CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();                         // brushed chrome: light top, darker middle band, light bottom
  CGFloat comps[16] = {0.97, 0.98, 0.99, 1,  0.74, 0.76, 0.79, 1,  0.47, 0.49, 0.53, 1,  0.84, 0.86, 0.88, 1};
  CGFloat locs[4] = {0, 0.46, 0.56, 1};
  CGGradientRef g = CGGradientCreateWithColorComponents(cs, comps, locs, 4);
  CGContextDrawLinearGradient(c, g, CGPointMake(0, o.origin.y), CGPointMake(0, o.origin.y + o.size.height), 0);
  CGGradientRelease(g); CGColorSpaceRelease(cs);
  [self fillRect:CGRectMake(o.origin.x, o.origin.y, o.size.width, o.size.height * 0.5f) top:[UIColor colorWithWhite:1 alpha:0.6] bottom:[UIColor colorWithWhite:1 alpha:0.0]];   // gloss
  CGContextRestoreGState(c);
  [WA_RGB(62, 67, 74) setStroke];                                              // thin dark outer edge
  UIBezierPath *oe = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(o, 0.5, 0.5) cornerRadius:MAX(1, rad - 0.5f)]; oe.lineWidth = 1; [oe stroke];
  [WA_RGB(28, 32, 38) setStroke]; ib.lineWidth = 1.6; [ib stroke];            // dark inner edge towards the glass
}
+ (UIImage *)metalBezelImageSize:(CGFloat)d width:(CGFloat)w radius:(CGFloat)rad {
  if ([self flatTheme]) {                                          // flat: a thin gap ring inside the green circle instead of the metal bezel
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(d, d), NO, 0);
    CGFloat gw = MAX(2, floorf(d * 0.04f)), inset = MAX(2, floorf(d * 0.035f)) + gw / 2;
    UIBezierPath *ring = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(inset, inset, d - 2 * inset, d - 2 * inset)];
    ring.lineWidth = gw; [[self flatCell] setStroke]; [ring stroke];
    UIImage *fi = UIGraphicsGetImageFromCurrentImageContext(); UIGraphicsEndImageContext();
    return fi;
  }
  static NSMutableDictionary *cache = nil; if (!cache) cache = [NSMutableDictionary dictionary];
  NSString *key = [NSString stringWithFormat:@"%.1f|%.1f|%.1f", d, w, rad];
  UIImage *hit = [cache objectForKey:key]; if (hit) return hit;
  UIGraphicsBeginImageContextWithOptions(CGSizeMake(d, d), NO, 0);
  [self drawMetalBezelInRect:CGRectMake(0, 0, d, d) width:w radius:rad];
  UIImage *img = UIGraphicsGetImageFromCurrentImageContext(); UIGraphicsEndImageContext();
  if (img) [cache setObject:img forKey:key];
  return img;
}

+ (UIColor *)darkLinen {
  if ([self flatTheme]) return [self flatBackground];
  static UIColor *c = nil; static dispatch_once_t once;
  dispatch_once(&once, ^{ c = [self patternBase:WA_RGB(35, 38, 43) stripeAlpha:0.08 stripeWhite:YES]; });
  return c;
}

// RGBA of any UIColor. getRed:green:blue:alpha: fails for grey colours (colorWithWhite:) on old iOS and leaves the values untouched, which painted
// every grey gradient solid black (the black band on the send arrow, the text field and the cloud).
static void WAColorRGBA(UIColor *col, CGFloat out[4]) {
  out[0] = out[1] = out[2] = 0; out[3] = 1;
  CGColorRef cg = col.CGColor; if (!cg) return;
  size_t n = CGColorGetNumberOfComponents(cg); const CGFloat *p = CGColorGetComponents(cg);
  if (n >= 4) { out[0] = p[0]; out[1] = p[1]; out[2] = p[2]; out[3] = p[3]; }
  else if (n == 2) { out[0] = out[1] = out[2] = p[0]; out[3] = p[1]; }
}
+ (void)fillRect:(CGRect)r top:(UIColor *)t bottom:(UIColor *)b {
  CGFloat a[4], z[4];
  WAColorRGBA(t, a); WAColorRGBA(b, z);
  CGFloat comps[8] = {a[0], a[1], a[2], a[3], z[0], z[1], z[2], z[3]};
  CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
  CGGradientRef g = CGGradientCreateWithColorComponents(cs, comps, NULL, 2);
  CGContextDrawLinearGradient(UIGraphicsGetCurrentContext(), g,
    CGPointMake(CGRectGetMinX(r), CGRectGetMinY(r)), CGPointMake(CGRectGetMinX(r), CGRectGetMaxY(r)), 0);
  CGGradientRelease(g);
  CGColorSpaceRelease(cs);
}

+ (CGFloat)tailWidth { return 7; }

// 50x40 point bubble with a pointer tail at the bottom corner. Tail side: right = outgoing, left = incoming.
// Cap insets keep the rounded corners and the tail in the fixed (unstretched) regions.
static int sBubR;                       // non-zero: corner radius override (iMessage style)
+ (UIImage *)bubbleTop:(UIColor *)top bottom:(UIColor *)bot border:(UIColor *)border tailRight:(BOOL)right round:(BOOL)rnd {
  CGFloat W = 50, H = 40, tw = [self tailWidth], r = sBubR ? sBubR : (rnd ? 15 : 4);   // classic iOS 6 look: almost square corners (or round)
  UIGraphicsBeginImageContextWithOptions(CGSizeMake(W, H), NO, 0);
  CGContextRef c = UIGraphicsGetCurrentContext();
  if (!right) { CGContextTranslateCTM(c, W, 0); CGContextScaleCTM(c, -1, 1); }
  CGFloat x0 = 1, x1 = W - 1 - tw, y0 = 1, y1 = H - 1;
  UIBezierPath *p = [UIBezierPath bezierPath];
  [p moveToPoint:CGPointMake(x0 + r, y0)];
  [p addLineToPoint:CGPointMake(x1 - r, y0)];
  [p addArcWithCenter:CGPointMake(x1 - r, y0 + r) radius:r startAngle:-M_PI_2 endAngle:0 clockwise:YES];
  [p addLineToPoint:CGPointMake(x1, y1 - (rnd ? 16 : 14))];
  [p addCurveToPoint:CGPointMake(W - 1, y1) controlPoint1:CGPointMake(x1, y1 - 5) controlPoint2:CGPointMake(x1 + 1.5, y1 - 1.5)];
  [p addLineToPoint:CGPointMake(x0 + r, y1)];
  [p addArcWithCenter:CGPointMake(x0 + r, y1 - r) radius:r startAngle:M_PI_2 endAngle:M_PI clockwise:YES];
  [p addLineToPoint:CGPointMake(x0, y0 + r)];
  [p addArcWithCenter:CGPointMake(x0 + r, y0 + r) radius:r startAngle:M_PI endAngle:M_PI * 1.5 clockwise:YES];
  [p closePath];
  CGContextSaveGState(c);
  [p addClip];
  [self fillRect:CGRectMake(0, 0, W, H) top:top bottom:bot];
  CGContextRestoreGState(c);
  [border setStroke];
  p.lineWidth = 1;
  [p stroke];
  UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
  UIGraphicsEndImageContext();
  UIEdgeInsets ins = sBubR ? (right ? UIEdgeInsetsMake(19, 19, 20, 24) : UIEdgeInsetsMake(19, 24, 20, 19)) : rnd ? (right ? UIEdgeInsetsMake(16, 16, 17, 22) : UIEdgeInsetsMake(16, 22, 17, 16)) : (right ? UIEdgeInsetsMake(12, 10, 14, 18) : UIEdgeInsetsMake(12, 18, 14, 10));
  return [img resizableImageWithCapInsets:ins resizingMode:UIImageResizingModeStretch];
}

// Aero bubble colours: {top, bottom, border} RGB. The gloss is a separate layer in the cell (a gloss baked into a stretchable image shows up as a white line).
static const int kBub[12][9] = {
  {228,250,200, 198,238,152, 139,181,99}, {214,236,255, 150,198,246, 96,146,200}, {208,248,244, 130,224,214, 76,170,162},
  {234,220,255, 194,164,240, 140,112,190}, {255,222,238, 244,164,204, 196,110,152}, {255,232,200, 250,190,120, 200,140,70},
  {255,250,200, 246,226,120, 196,176,70}, {255,212,208, 240,140,132, 190,88,80}, {240,242,245, 200,205,212, 150,156,166},
  {255,255,255, 229,229,229, 184,184,184},
  {196,228,253, 146,200,246, 74,140,204},      // 10: iMessage style (iOS 6), sent: light sky blue
  {240,240,242, 214,214,219, 150,150,160}};     // 11: iMessage style (iOS 6), received: light grey
+ (NSArray *)bubbleColorNames { return [NSArray arrayWithObjects:WAT(@"Verde"), WAT(@"Azzurro"), WAT(@"Turchese"), WAT(@"Viola"), WAT(@"Rosa"), WAT(@"Arancio"), WAT(@"Giallo"), WAT(@"Rosso"), WAT(@"Grigio"), WAT(@"Bianco"), nil]; }
static int BubIdx(BOOL out) {
  NSNumber *n = [[NSUserDefaults standardUserDefaults] objectForKey:out ? @"wa_bubout" : @"wa_bubin"];
  int i = n ? [n intValue] : (out ? 0 : 9); return i < 0 || i > 9 ? (out ? 0 : 9) : i;
}
+ (int)bubbleColorIndexOutgoing:(BOOL)out { return BubIdx(out); }
+ (void)setBubbleColorIndex:(int)i outgoing:(BOOL)out {
  [[NSUserDefaults standardUserDefaults] setInteger:i forKey:out ? @"wa_bubout" : @"wa_bubin"]; [[NSUserDefaults standardUserDefaults] synchronize];
  [[NSNotificationCenter defaultCenter] postNotificationName:@"WABubbleColorChanged" object:nil];
  [[NSNotificationCenter defaultCenter] postNotificationName:@"WAThemeChanged" object:nil];       // open chats redraw their bubbles right away
}
static NSString *sCurChat = nil;
+ (void)setCurrentChat:(NSString *)cid { sCurChat = [cid copy]; }
+ (int)chatBubbleIndex:(NSString *)cid outgoing:(BOOL)out {
  if (![cid length]) return -1;
  NSNumber *n = [[NSUserDefaults standardUserDefaults] objectForKey:[NSString stringWithFormat:@"wa_cb%@_%@", out ? @"o" : @"i", cid]];
  int i = n ? [n intValue] : -1; return i < 0 || i > 9 ? -1 : i;
}
+ (void)setChatBubbleIndex:(int)i outgoing:(BOOL)out forChat:(NSString *)cid {
  if (![cid length]) return;
  NSString *k = [NSString stringWithFormat:@"wa_cb%@_%@", out ? @"o" : @"i", cid];
  if (i < 0) [[NSUserDefaults standardUserDefaults] removeObjectForKey:k]; else [[NSUserDefaults standardUserDefaults] setInteger:i forKey:k];
  [[NSUserDefaults standardUserDefaults] synchronize];
  [[NSNotificationCenter defaultCenter] postNotificationName:@"WABubbleColorChanged" object:nil];
  [[NSNotificationCenter defaultCenter] postNotificationName:@"WAThemeChanged" object:nil];
}
+ (BOOL)imessageAvailable { return NO; }   // hidden until the bubbles can be faithful to iOS 6
+ (int)bubbleStyle { if ([self flatTheme]) return 2; NSUserDefaults *d = [NSUserDefaults standardUserDefaults]; return ([d boolForKey:@"wa_bubimsg"] && [self imessageAvailable]) ? 2 : ([d boolForKey:@"wa_bubround"] ? 1 : 0); }
+ (UIImage *)imessageWallpaper {              // light blue-grey linen, like the iOS 6 Messages backdrop (drawn in code)
  CGSize sz = CGSizeMake(320, 480);
  UIGraphicsBeginImageContextWithOptions(sz, YES, 1);
  CGContextRef c = UIGraphicsGetCurrentContext();
  [WA_RGB(214, 220, 234) setFill]; CGContextFillRect(c, CGRectMake(0, 0, sz.width, sz.height));
  CGFloat x, y;
  for (y = 0; y < sz.height; y += 2) { [[UIColor colorWithWhite:(((int)y / 2) % 2) ? 1 : 0.2 alpha:0.07] setFill]; CGContextFillRect(c, CGRectMake(0, y, sz.width, 1)); }
  for (x = 0; x < sz.width; x += 2) { [[UIColor colorWithWhite:(((int)x / 2) % 2) ? 1 : 0.2 alpha:0.06] setFill]; CGContextFillRect(c, CGRectMake(x, 0, 1, sz.height)); }
  UIImage *im = UIGraphicsGetImageFromCurrentImageContext(); UIGraphicsEndImageContext();
  return im;
}
+ (void)setBubbleStyle:(int)s {
  NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
  if ([self flatTheme]) { [d setInteger:MAX(0, MIN(1, s)) forKey:@"wa_flatbub"]; [d synchronize]; return; }      // the iOS 7 theme keeps its own choice (no iMessage wallpaper handling)
  int old = [self bubbleStyle];
  [d setBool:(s >= 1) forKey:@"wa_bubround"]; [d setBool:(s == 2) forKey:@"wa_bubimsg"];
  NSFileManager *fm = [NSFileManager defaultManager]; NSString *dir = [WASettings documentsPath];
  NSString *wp = [dir stringByAppendingPathComponent:@"wp_globaldefault.jpg"], *bk = [dir stringByAppendingPathComponent:@"wp_before_imessage.jpg"];
  if (s == 2 && old != 2) {                    // iMessage picked: remember the current wallpaper, then use the iMessage one
    [fm removeItemAtPath:bk error:NULL]; if ([fm fileExistsAtPath:wp]) [fm copyItemAtPath:wp toPath:bk error:NULL];
    [d setBool:[fm fileExistsAtPath:wp] forKey:@"wa_imsgprevwp"]; [d setBool:YES forKey:@"wa_imsgwp"];
    [WASettings setChatWallpaper:[self imessageWallpaper] forId:@"globaldefault"];
  } else if (s != 2 && old == 2 && [d boolForKey:@"wa_imsgwp"]) {      // leaving iMessage: put the previous wallpaper back
    [d setBool:NO forKey:@"wa_imsgwp"];
    if ([d boolForKey:@"wa_imsgprevwp"] && [fm fileExistsAtPath:bk]) { [fm removeItemAtPath:wp error:NULL]; [fm copyItemAtPath:bk toPath:wp error:NULL]; [[NSNotificationCenter defaultCenter] postNotificationName:@"WAThemeChanged" object:nil]; }
    else [WASettings setChatWallpaper:nil forId:@"globaldefault"];
  }
  [d synchronize];
}
+ (UIImage *)bubbleStyle:(int)s colorIndex:(int)i outgoing:(BOOL)out { if ([self flatTheme]) return [self flatBubbleOutgoing:out style:s colorIndex:i]; return s == 2 ? [self bubbleIndex:(out ? 10 : 11) outgoing:out round:YES] : [self bubbleIndex:i outgoing:out round:(s == 1)]; }
+ (UIImage *)bubbleForOutgoing:(BOOL)out { if ([self flatTheme]) return [self flatBubbleOutgoing:out]; if ([self bubbleStyle] == 2) return [self bubbleIndex:(out ? 10 : 11) outgoing:out round:YES]; int o = [self chatBubbleIndex:sCurChat outgoing:out]; return [self bubbleIndex:(o >= 0 ? o : BubIdx(out)) outgoing:out]; }
+ (UIImage *)trashIcon:(CGFloat)s color:(UIColor *)col {
  UIGraphicsBeginImageContextWithOptions(CGSizeMake(s, s), NO, 0);
  CGContextRef c = UIGraphicsGetCurrentContext();
  [col setFill]; [col setStroke];
  CGFloat u = s / 20.0;
  CGContextFillRect(c, CGRectMake(3 * u, 4 * u, 14 * u, 2 * u));                      // lid
  UIBezierPath *h = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(7.5 * u, 1.5 * u, 5 * u, 3 * u) cornerRadius:u]; h.lineWidth = 1.6 * u; [h stroke];   // handle
  UIBezierPath *b = [UIBezierPath bezierPath];                                         // body
  [b moveToPoint:CGPointMake(4.5 * u, 7.5 * u)]; [b addLineToPoint:CGPointMake(15.5 * u, 7.5 * u)];
  [b addLineToPoint:CGPointMake(14.5 * u, 18 * u)]; [b addLineToPoint:CGPointMake(5.5 * u, 18 * u)]; [b closePath]; [b fill];
  CGContextSetBlendMode(c, kCGBlendModeClear);
  CGFloat xs[3] = {7.6 * u, 10 * u, 12.4 * u}; int i;
  for (i = 0; i < 3; i++) CGContextFillRect(c, CGRectMake(xs[i] - 0.5 * u, 9.5 * u, 1.1 * u, 6.5 * u));
  UIImage *img = UIGraphicsGetImageFromCurrentImageContext(); UIGraphicsEndImageContext();
  return img;
}
+ (UIImage *)bubbleIndex:(int)i outgoing:(BOOL)out {
  return [self bubbleIndex:i outgoing:out round:[[NSUserDefaults standardUserDefaults] boolForKey:@"wa_bubround"]];
}
+ (UIImage *)bubbleIndex:(int)i outgoing:(BOOL)out round:(BOOL)round {
  static UIImage *cache[2][2][12];
  int rs = round ? 1 : 0;
  if (i < 0 || i > 11) i = out ? 0 : 9;
  if (!cache[rs][out ? 1 : 0][i]) {
    const int *q = kBub[i];
    sBubR = (i >= 10) ? 18 : 0;
    cache[rs][out ? 1 : 0][i] = [self bubbleTop:WA_RGB(q[0], q[1], q[2]) bottom:WA_RGB(q[3], q[4], q[5]) border:WA_RGB(q[6], q[7], q[8]) tailRight:out round:round];
    sBubR = 0;
  }
  return cache[rs][out ? 1 : 0][i];
}
+ (UIImage *)flatBubbleOutgoing:(BOOL)out { return [self flatBubbleOutgoing:out style:[self bubbleStyleSetting] colorIndex:BubIdx(out)]; }
+ (UIImage *)flatBubbleOutgoing:(BOOL)out style:(int)st colorIndex:(int)ci {      // style 0 = Classico, 1 = Rotonde
  static UIImage *cache[2][3][10];
  if (ci < 0 || ci > 9) ci = out ? 0 : 9;
  int k = out ? 1 : 0, r = (st < 0 || st > 1) ? 1 : st;
  if (!cache[k][r][ci]) {
    BOOL dk = [self darkTheme];
    const int *q = kBub[ci];
    UIColor *fill, *bd;
    if (dk) {
      if (ci == (out ? 0 : 9)) { fill = out ? WA_RGB(24, 88, 44) : WA_RGB(44, 44, 48); bd = out ? WA_RGB(30, 104, 52) : WA_RGB(58, 58, 62); }
      else { fill = WA_RGB(q[3] * 45 / 100, q[4] * 45 / 100, q[5] * 45 / 100); bd = WA_RGB(q[3] * 55 / 100, q[4] * 55 / 100, q[5] * 55 / 100); }
    } else if (ci == (out ? 0 : 9)) { fill = out ? WA_RGB(220, 248, 198) : [UIColor whiteColor]; bd = out ? WA_RGB(196, 228, 174) : WA_RGB(222, 222, 227); }
    else { fill = WA_RGB(q[0], q[1], q[2]); bd = WA_RGB(q[3], q[4], q[5]); }
    sBubR = (r == 1) ? 17 : 8;
    cache[k][r][ci] = [self bubbleTop:fill bottom:fill border:bd tailRight:out round:YES];
    sBubR = 0;
  }
  return cache[k][r][ci];
}
+ (int)bubbleStyleSetting {
  NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
  if ([self flatTheme]) { NSNumber *n = [d objectForKey:@"wa_flatbub"]; return n ? MAX(0, MIN(1, [n intValue])) : 1; }      // iOS 7 theme: Classico / Rotonde (default); an old "Quadrate" choice (2) becomes Rotonde
  return [d boolForKey:@"wa_bubround"] ? 1 : 0;
}       // the saved choice (the flat theme always reports 2 to the message cells)
+ (UIImage *)bubbleOutgoing { return [self bubbleForOutgoing:YES]; }
+ (UIImage *)bubbleIncoming { return [self bubbleForOutgoing:NO]; }

+ (UIImage *)sendButtonImage {
  if ([self flatTheme]) return [self flatBarGlyph:3];
  CGSize sz = CGSizeMake(44, 30);
  UIGraphicsBeginImageContextWithOptions(sz, NO, 0);
  CGContextRef c = UIGraphicsGetCurrentContext();
  UIBezierPath *p = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(0.5, 0.5, 43, 29) cornerRadius:8];
  CGContextSaveGState(c);
  [p addClip];
  [self fillRect:CGRectMake(0, 0, 44, 30) top:WA_RGB(140, 195, 245) bottom:WA_RGB(31, 111, 208)];
  CGContextClipToRect(c, CGRectMake(0, 0, 44, 15));
  [self fillRect:CGRectMake(0, 0, 44, 15) top:[UIColor colorWithRed:1 green:1 blue:1 alpha:0.45] bottom:[UIColor colorWithRed:1 green:1 blue:1 alpha:0.05]];
  CGContextRestoreGState(c);
  [WA_RGB(27, 79, 147) setStroke];
  [p stroke];
  [[UIColor whiteColor] setFill];
  UIBezierPath *a = [UIBezierPath bezierPath];       // paper airplane
  [a moveToPoint:CGPointMake(11, 15)]; [a addLineToPoint:CGPointMake(34, 6)];
  [a addLineToPoint:CGPointMake(27, 24)]; [a addLineToPoint:CGPointMake(20, 18)]; [a closePath];
  [a fill];
  [WA_RGB(150, 190, 235) setFill];
  UIBezierPath *f = [UIBezierPath bezierPath];       // fold shading
  [f moveToPoint:CGPointMake(20, 18)]; [f addLineToPoint:CGPointMake(34, 6)]; [f addLineToPoint:CGPointMake(22, 24)]; [f closePath];
  [f fill];
  UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
  UIGraphicsEndImageContext();
  return img;
}

+ (UIImage *)micImageActive:(BOOL)active {
  if ([self flatTheme] && !active) return [self flatBarGlyph:2];
  UIGraphicsBeginImageContextWithOptions(CGSizeMake(28, 28), NO, 0);
  UIColor *col = active ? WA_RGB(220, 40, 30) : WA_RGB(70, 86, 110);
  [col setFill]; [col setStroke];
  [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(10, 2, 8, 15) cornerRadius:4] fill];
  UIBezierPath *u = [UIBezierPath bezierPathWithArcCenter:CGPointMake(14, 12) radius:7.5 startAngle:0 endAngle:M_PI clockwise:YES];
  u.lineWidth = 2; [u stroke];
  [[UIBezierPath bezierPathWithRect:CGRectMake(13, 19.5, 2, 4)] fill];
  [[UIBezierPath bezierPathWithRect:CGRectMake(9, 23.5, 10, 2)] fill];
  UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
  UIGraphicsEndImageContext();
  return img;
}

+ (UIView *)titleViewWithText:(NSString *)text {
  UIFont *f = [UIFont boldSystemFontOfSize:19];
  CGFloat tw = ceilf([text sizeWithFont:f].width);
  if (tw > 150) tw = 150;                       // stays clear of the back button and the right-hand buttons
  UIView *v = [[UIView alloc] initWithFrame:CGRectMake(0, 0, tw + 4, 30)];
  UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, tw + 4, 30)];
  l.textAlignment = NSTextAlignmentCenter; l.lineBreakMode = NSLineBreakByTruncatingTail;
  l.text = text; l.font = f; l.textColor = [self flatTheme] ? [self flatText] : [UIColor whiteColor]; l.backgroundColor = [UIColor clearColor];
  if (![self flatTheme]) { l.shadowColor = [UIColor colorWithRed:0 green:0 blue:0 alpha:0.5]; l.shadowOffset = CGSizeMake(0, -1); }
  [v addSubview:l];
  return v;
}

+ (UIImage *)avatarForName:(NSString *)name size:(CGFloat)s {
  static NSCache *cache = nil;
  if (!cache) { cache = [[NSCache alloc] init]; cache.countLimit = ([[NSProcessInfo processInfo] physicalMemory] < 700ULL * 1024 * 1024 ? 60 : 120); }
  BOOL flatAv = [self flatTheme];
  NSString *key = [NSString stringWithFormat:@"%@%@|%.0f", flatAv ? @"f|" : @"", name ? name : @"", s];
  UIImage *hit = [cache objectForKey:key];
  if (hit) return hit;
  static const CGFloat pal[6][6] = {
    {240,176,96, 224,144,58}, {124,199,133, 74,154,85}, {176,138,224, 138,95,192},
    {224,120,144, 201,80,107}, {111,176,224, 63,143,196}, {168,184,96, 123,138,58}};
  NSUInteger idx = [name length] ? ([name characterAtIndex:0] % 6) : 0;
  const CGFloat *q = pal[idx];
  UIGraphicsBeginImageContextWithOptions(CGSizeMake(s, s), NO, 0);
  CGContextRef c = UIGraphicsGetCurrentContext();
  UIBezierPath *p = flatAv ? [UIBezierPath bezierPathWithOvalInRect:CGRectMake(0, 0, s, s)] : [UIBezierPath bezierPathWithRoundedRect:CGRectMake(0.5, 0.5, s - 1, s - 1) cornerRadius:s * 0.12];
  CGContextSaveGState(c);
  [p addClip];
  if (flatAv) { [WA_RGB(q[0], q[1], q[2]) setFill]; CGContextFillRect(c, CGRectMake(0, 0, s, s)); }
  else [self fillRect:CGRectMake(0, 0, s, s) top:WA_RGB(q[0], q[1], q[2]) bottom:WA_RGB(q[3], q[4], q[5])];
  CGContextRestoreGState(c);
  if (!flatAv) { [[UIColor colorWithRed:0 green:0 blue:0 alpha:0.35] setStroke]; [p stroke]; }
  NSString *ini = [name length] ? [[name substringToIndex:1] uppercaseString] : @"?";
  [[UIColor whiteColor] set];
  if ([ini isEqualToString:@"+"]) {                         // a drawn plus, exactly centred and nudged slightly down (the "+" glyph sits too high)
    CGFloat L = floorf(s * 0.46), th = MAX(3, floorf(s * 0.11)), cx = s / 2, cy = s / 2 + s * 0.04;
    CGContextSetShadowWithColor(c, CGSizeMake(0, -1), 0, [UIColor colorWithWhite:0 alpha:0.25].CGColor);
    CGContextFillRect(c, CGRectMake(cx - L / 2, cy - th / 2, L, th)); CGContextFillRect(c, CGRectMake(cx - th / 2, cy - L / 2, th, L));
  } else
  [ini drawInRect:CGRectMake(0, s * 0.2, s, s * 0.7) withFont:[UIFont boldSystemFontOfSize:s * 0.5]
    lineBreakMode:NSLineBreakByClipping alignment:NSTextAlignmentCenter];
  UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
  UIGraphicsEndImageContext();
  if (img) [cache setObject:img forKey:key];
  return img;
}

+ (UIImage *)tabIcon:(int)w {
  if (w == 4) {                                                       // the supplied handset artwork (alpha mask)
    static UIImage *ci = nil;
    if (!ci) { NSString *pp = [[NSBundle mainBundle] pathForResource:@"tab_calls" ofType:@"png"]; UIImage *raw = pp ? [UIImage imageWithContentsOfFile:pp] : nil; if (raw) ci = [UIImage imageWithCGImage:raw.CGImage scale:2 orientation:UIImageOrientationUp]; }
    if (ci) return ci;
  }
  UIGraphicsBeginImageContextWithOptions(CGSizeMake(30, 30), NO, 0);
  CGContextRef c = UIGraphicsGetCurrentContext();
  WADrawTabShape(w, c);
  UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
  UIGraphicsEndImageContext();
  return img;
}

// The same pictures as tabIcon: but drawn as vectors at any size (alpha mask), so they stay sharp when large. 10 = archive box, 11 = star.
+ (UIImage *)glyphMask:(int)w size:(CGFloat)pt {
  UIGraphicsBeginImageContextWithOptions(CGSizeMake(pt, pt), NO, 0);
  CGContextRef c = UIGraphicsGetCurrentContext();
  CGContextScaleCTM(c, pt / 30.0f, pt / 30.0f);
  WADrawTabShape(w, c);
  UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
  UIGraphicsEndImageContext();
  return img;
}

+ (UIImage *)scaled:(UIImage *)img max:(CGFloat)m {
  CGSize s = img.size;
  CGFloat sc = MIN(1.0, m / MAX(s.width, s.height));
  if (sc >= 1.0) return img;
  CGSize n = CGSizeMake(floorf(s.width * sc), floorf(s.height * sc));
  UIGraphicsBeginImageContextWithOptions(n, NO, 1.0);
  [img drawInRect:CGRectMake(0, 0, n.width, n.height)];
  UIImage *o = UIGraphicsGetImageFromCurrentImageContext();
  UIGraphicsEndImageContext();
  return o;
}

+ (NSString *)clock:(NSDate *)d {
  static NSDateFormatter *f = nil; static dispatch_once_t once;
  dispatch_once(&once, ^{ f = [[NSDateFormatter alloc] init]; [f setDateStyle:NSDateFormatterNoStyle]; [f setTimeStyle:NSDateFormatterShortStyle]; });
  return [f stringFromDate:d ? d : [NSDate date]];
}

+ (void)alert:(NSString *)msg {
  UIAlertView *a = [[UIAlertView alloc] initWithTitle:nil message:msg delegate:nil cancelButtonTitle:@"OK" otherButtonTitles:nil];
  [a show];
}

#pragma mark - Chat chrome (wallpaper, ticks, input bar, header icons)

+ (CGFloat)fs:(CGFloat)size {
  return (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad) ? floorf(size * 1.12f) : size;
}

// Chat background colour behind the wallpaper image (shown for a moment while the image decodes, and as the fallback).
+ (UIColor *)chatWallpaper {
  if ([self flatTheme]) return [self flatChatBg];
  return WA_RGB(226, 219, 205);
}

// Default wallpaper: the bundled doodle artwork (wp_p*.jpg portrait for iPhone, wp_l*.jpg landscape for iPad).
// Light themes use the cream one, the dark theme the dark one. Decoded once (about 4 MB) and shared by every chat.
+ (UIImage *)defaultChatWallpaper {
  static UIImage *cache[2]; static BOOL tried[2];
  BOOL pad = (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad);
  int slot = [self darkTheme] ? 1 : 0;
  if (tried[slot]) return cache[slot];
  tried[slot] = YES;
  int n = pad ? (slot ? 7 : 1) : (slot ? 1 : 2);
  NSString *path = [[NSBundle mainBundle] pathForResource:[NSString stringWithFormat:pad ? @"wp_l%d" : @"wp_p%d", n] ofType:@"jpg"];
  cache[slot] = path ? [UIImage imageWithContentsOfFile:path] : nil;
  return cache[slot];
}

// Puts the default wallpaper as the bottom-most subview of a preview area (settings previews).
+ (void)addDefaultWallpaperTo:(UIView *)v {
  UIImage *im = [self defaultChatWallpaper]; if (!im) return;
  UIImageView *iv = [[UIImageView alloc] initWithFrame:v.bounds]; iv.tag = 7790;
  iv.image = im; iv.contentMode = UIViewContentModeScaleAspectFill; iv.clipsToBounds = YES;
  iv.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
  [v insertSubview:iv atIndex:0];
}

+ (UIImage *)ticksForState:(WAMsgState)st {
  static UIImage *cache[4];
  if (cache[st]) return cache[st];
  UIGraphicsBeginImageContextWithOptions(CGSizeMake(20, 12), NO, 0);
  UIColor *col = (st == WAMsgRead) ? WA_RGB(40, 150, 240) : WA_RGB(128, 134, 140);
  [col setStroke];
  if (st == WAMsgSending) {
    UIBezierPath *c = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(10.5, 1.5, 9, 9)];
    c.lineWidth = 1.2; [c stroke];
    UIBezierPath *h = [UIBezierPath bezierPath];
    [h moveToPoint:CGPointMake(15, 3.5)]; [h addLineToPoint:CGPointMake(15, 6)]; [h addLineToPoint:CGPointMake(17, 7)];
    h.lineWidth = 1.2; [h stroke];
  } else {
    for (int k = (st == WAMsgSent ? 1 : 0); k < 2; k++) {
      CGFloat ox = k * 4.5;
      UIBezierPath *t = [UIBezierPath bezierPath];
      [t moveToPoint:CGPointMake(1 + ox, 6.5)]; [t addLineToPoint:CGPointMake(4.4 + ox, 10)]; [t addLineToPoint:CGPointMake(10.8 + ox, 1.8)];
      t.lineWidth = 1.8; t.lineCapStyle = kCGLineCapRound; t.lineJoinStyle = kCGLineJoinRound;
      [t stroke];
    }
  }
  UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
  UIGraphicsEndImageContext();
  cache[st] = img;
  return img;
}

+ (UIImage *)playBadge {
  static UIImage *i = nil;
  if (i) return i;
  UIGraphicsBeginImageContextWithOptions(CGSizeMake(44, 44), NO, 0);
  UIBezierPath *c = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(1, 1, 42, 42)];
  [[UIColor colorWithRed:0 green:0 blue:0 alpha:0.55] setFill]; [c fill];
  [[UIColor whiteColor] setStroke]; c.lineWidth = 2; [c stroke];
  UIBezierPath *t = [UIBezierPath bezierPath];
  [t moveToPoint:CGPointMake(17, 12)]; [t addLineToPoint:CGPointMake(17, 32)]; [t addLineToPoint:CGPointMake(33, 22)]; [t closePath];
  [[UIColor whiteColor] setFill]; [t fill];
  i = UIGraphicsGetImageFromCurrentImageContext();
  UIGraphicsEndImageContext();
  return i;
}

// Light metallic button face (rounded square) behind the microphone, like the sticker button.
+ (UIImage *)greyButtonImage {
  static UIImage *i = nil;
  if ([self flatTheme]) return WAFlatSolid([UIColor clearColor], CGSizeMake(36, 32));
  if (i) return i;
  UIGraphicsBeginImageContextWithOptions(CGSizeMake(36, 32), NO, 0);
  CGContextRef c = UIGraphicsGetCurrentContext();
  UIBezierPath *p = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(1, 1, 34, 30) cornerRadius:7];
  CGContextSaveGState(c); [p addClip];
  [self fillRect:CGRectMake(0, 0, 36, 32) top:WA_RGB(253, 253, 254) bottom:WA_RGB(206, 212, 222)];
  CGContextRestoreGState(c);
  [WA_RGB(130, 138, 154) setStroke]; p.lineWidth = 1; [p stroke];
  UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
  UIGraphicsEndImageContext();
  i = img;
  return i;
}

// Metallic input bar: light grey gradient with a fine dark line on top and a light one at the bottom.
+ (UIImage *)inputBarBackground {
  static UIImage *i = nil;
  if ([self flatTheme]) {
    static UIImage *fi = nil;
    if (!fi) { UIGraphicsBeginImageContextWithOptions(CGSizeMake(4, 44), YES, 0); CGContextRef fc = UIGraphicsGetCurrentContext();
      [[self flatBar] setFill]; CGContextFillRect(fc, CGRectMake(0, 0, 4, 44)); [[self flatLine] setFill]; CGContextFillRect(fc, CGRectMake(0, 0, 4, 0.5f));
      fi = [UIGraphicsGetImageFromCurrentImageContext() resizableImageWithCapInsets:UIEdgeInsetsMake(6, 0, 6, 0) resizingMode:UIImageResizingModeStretch]; UIGraphicsEndImageContext(); }
    return fi;
  }
  if (i) return i;
  UIGraphicsBeginImageContextWithOptions(CGSizeMake(4, 44), YES, 0);
  CGContextRef c = UIGraphicsGetCurrentContext();
  [self fillRect:CGRectMake(0, 0, 4, 44) top:WA_RGB(232, 235, 241) bottom:WA_RGB(188, 196, 210)];
  [WA_RGB(146, 154, 168) setFill]; CGContextFillRect(c, CGRectMake(0, 0, 4, 1));
  [[UIColor colorWithWhite:1 alpha:0.55] setFill]; CGContextFillRect(c, CGRectMake(0, 1, 4, 1));
  [WA_RGB(120, 128, 142) setFill]; CGContextFillRect(c, CGRectMake(0, 43, 4, 1));
  UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
  UIGraphicsEndImageContext();
  i = [img resizableImageWithCapInsets:UIEdgeInsetsMake(6, 0, 6, 0) resizingMode:UIImageResizingModeStretch];
  return i;
}

+ (UIImage *)pillImage {
  static UIImage *i = nil;
  if ([self flatTheme]) {
    static UIImage *fp = nil;
    if (!fp) { UIGraphicsBeginImageContextWithOptions(CGSizeMake(30, 30), NO, 0);
      UIBezierPath *fq = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(0.5f, 0.5f, 29, 29) cornerRadius:14.5f];
      [([self darkTheme] ? [self flatField] : [UIColor whiteColor]) setFill]; [fq fill]; [[self flatLine] setStroke]; fq.lineWidth = 0.7f; [fq stroke];
      fp = [UIGraphicsGetImageFromCurrentImageContext() resizableImageWithCapInsets:UIEdgeInsetsMake(14, 14, 14, 14) resizingMode:UIImageResizingModeStretch]; UIGraphicsEndImageContext(); }
    return fp;
  }
  if (i) return i;
  UIGraphicsBeginImageContextWithOptions(CGSizeMake(30, 30), NO, 0);
  CGContextRef c = UIGraphicsGetCurrentContext();
  UIBezierPath *p = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(0.5, 0.5, 29, 29) cornerRadius:6];
  [[UIColor whiteColor] setFill]; [p fill];
  CGContextSaveGState(c); [p addClip];                                            // sunken look: soft shadow just inside the top and left edge
  [self fillRect:CGRectMake(0, 0, 30, 7) top:[UIColor colorWithWhite:0 alpha:0.16] bottom:[UIColor colorWithWhite:0 alpha:0]];
  CGContextRestoreGState(c);
  [WA_RGB(150, 156, 166) setStroke]; p.lineWidth = 1; [p stroke];
  UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
  UIGraphicsEndImageContext();
  i = [img resizableImageWithCapInsets:UIEdgeInsetsMake(8, 8, 8, 8) resizingMode:UIImageResizingModeStretch];
  return i;
}

+ (UIImage *)stickerButtonImage {
  static UIImage *i = nil;
  if ([self flatTheme]) return [self flatBarGlyph:1];
  if (i) return i;
  UIGraphicsBeginImageContextWithOptions(CGSizeMake(32, 32), NO, 0);
  CGContextRef c = UIGraphicsGetCurrentContext();
  UIBezierPath *p = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(1, 1, 30, 30) cornerRadius:7];
  CGContextSaveGState(c); [p addClip];
  [self fillRect:CGRectMake(0, 0, 32, 32) top:WA_RGB(253, 253, 254) bottom:WA_RGB(206, 212, 222)];
  CGContextRestoreGState(c);
  [WA_RGB(130, 138, 154) setStroke]; p.lineWidth = 1; [p stroke];
  // white sticker with a peeled bottom-right corner
  CGContextSaveGState(c);
  CGContextSetShadowWithColor(c, CGSizeMake(0, 1), 1.5, [UIColor colorWithWhite:0 alpha:0.35].CGColor);
  [[UIColor whiteColor] setFill];
  UIBezierPath *s = [UIBezierPath bezierPath];
  [s moveToPoint:CGPointMake(10, 6)]; [s addLineToPoint:CGPointMake(22, 6)]; [s addQuadCurveToPoint:CGPointMake(26, 10) controlPoint:CGPointMake(26, 6)];
  [s addLineToPoint:CGPointMake(26, 18)]; [s addLineToPoint:CGPointMake(18, 26)]; [s addLineToPoint:CGPointMake(10, 26)];
  [s addQuadCurveToPoint:CGPointMake(6, 22) controlPoint:CGPointMake(6, 26)]; [s addLineToPoint:CGPointMake(6, 10)]; [s addQuadCurveToPoint:CGPointMake(10, 6) controlPoint:CGPointMake(6, 6)];
  [s closePath]; [s fill];
  CGContextRestoreGState(c);
  [WA_RGB(150, 158, 174) setStroke]; s.lineWidth = 0.8; [s stroke];
  // folded corner
  UIBezierPath *f = [UIBezierPath bezierPath];
  [f moveToPoint:CGPointMake(26, 18)]; [f addLineToPoint:CGPointMake(18, 26)]; [f addLineToPoint:CGPointMake(18, 20.5)]; [f addQuadCurveToPoint:CGPointMake(20.5, 18) controlPoint:CGPointMake(18, 18)]; [f closePath];
  [WA_RGB(176, 186, 204) setFill]; [f fill];
  // face
  [WA_RGB(70, 90, 124) setFill];
  [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(11, 11.5, 3, 3.4)] fill];
  [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(18, 11.5, 3, 3.4)] fill];
  UIBezierPath *m = [UIBezierPath bezierPath]; m.lineWidth = 1.6; m.lineCapStyle = kCGLineCapRound;
  [m moveToPoint:CGPointMake(11, 17.5)]; [m addQuadCurveToPoint:CGPointMake(21, 17.5) controlPoint:CGPointMake(16, 23)];
  [WA_RGB(70, 90, 124) setStroke]; [m stroke];
  UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
  UIGraphicsEndImageContext();
  i = img;
  return i;
}

+ (UIImage *)attachButtonImage {
  static UIImage *i = nil;
  if ([self flatTheme]) return [self flatBarGlyph:0];
  if (i) return i;
  UIGraphicsBeginImageContextWithOptions(CGSizeMake(32, 32), NO, 0);
  CGContextRef c = UIGraphicsGetCurrentContext();
  UIBezierPath *p = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(1, 1, 30, 30) cornerRadius:7];
  CGContextSaveGState(c);
  [p addClip];
  [self fillRect:CGRectMake(0, 0, 32, 32) top:WA_RGB(172, 190, 214) bottom:WA_RGB(88, 112, 150)];
  CGContextClipToRect(c, CGRectMake(0, 0, 32, 15));                       // soft gloss on the upper half
  [self fillRect:CGRectMake(0, 0, 32, 15) top:[UIColor colorWithWhite:1 alpha:0.38] bottom:[UIColor colorWithWhite:1 alpha:0.04]];
  CGContextRestoreGState(c);
  [WA_RGB(52, 70, 104) setStroke]; p.lineWidth = 1; [p stroke];
  [[UIColor whiteColor] setFill];
  UIBezierPath *a = [UIBezierPath bezierPath];
  [a moveToPoint:CGPointMake(16, 7)]; [a addLineToPoint:CGPointMake(24, 16)]; [a addLineToPoint:CGPointMake(19, 16)];
  [a addLineToPoint:CGPointMake(19, 25)]; [a addLineToPoint:CGPointMake(13, 25)]; [a addLineToPoint:CGPointMake(13, 16)];
  [a addLineToPoint:CGPointMake(8, 16)]; [a closePath];
  [a fill];
  UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
  UIGraphicsEndImageContext();
  i = img;
  return i;
}

+ (UIImage *)navIcon:(int)which {
  UIGraphicsBeginImageContextWithOptions(CGSizeMake(28, 28), NO, 0);
  UIColor *navInk = [self flatTheme] ? [self flatBlue] : [UIColor whiteColor];
  [navInk setFill]; [navInk setStroke];
  if (which == 0) {            // handset
    if (!WADrawHandsetArt(28, navInk)) WADrawHandset();
  } else if (which == 1) {     // video camera
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(2, 8, 16, 13) cornerRadius:3] fill];
    UIBezierPath *t = [UIBezierPath bezierPath];
    [t moveToPoint:CGPointMake(19.5, 12)]; [t addLineToPoint:CGPointMake(26, 8)]; [t addLineToPoint:CGPointMake(26, 21)]; [t addLineToPoint:CGPointMake(19.5, 17)];
    [t closePath]; [t fill];
  } else {                     // info
    UIBezierPath *ring = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(3, 3, 22, 22)];
    ring.lineWidth = 2; [ring stroke];
    [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(12.4, 7.2, 3.4, 3.4)] fill];
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(12.5, 12, 3, 9) cornerRadius:1] fill];
  }
  UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
  UIGraphicsEndImageContext();
  return img;
}

+ (NSInteger)daysAgo:(NSDate *)d {
  NSCalendar *cal = [NSCalendar currentCalendar];
  unsigned u = NSYearCalendarUnit | NSMonthCalendarUnit | NSDayCalendarUnit;
  NSDate *a = [cal dateFromComponents:[cal components:u fromDate:d]];
  NSDate *b = [cal dateFromComponents:[cal components:u fromDate:[NSDate date]]];
  if (!a || !b) return 99;
  return (NSInteger)floor([b timeIntervalSinceDate:a] / 86400.0 + 0.5);
}

+ (NSString *)listDate:(NSDate *)d {
  if (!d) return @"";
  NSInteger n = [self daysAgo:d];
  static NSDateFormatter *wd = nil, *full = nil;
  if (!wd) {
    wd = [[NSDateFormatter alloc] init]; [wd setDateFormat:@"EEEE"];
    full = [[NSDateFormatter alloc] init]; [full setDateFormat:@"dd/MM/yyyy"];
  }
  if (n <= 0) return [self clock:d];
  if (n == 1) return WAT(@"Yesterday");
  if (n < 7) return [wd stringFromDate:d];
  return [full stringFromDate:d];
}

+ (NSString *)lastSeen:(NSDate *)d {
  if (!d) return @"";
  NSInteger n = [self daysAgo:d];
  static NSDateFormatter *f = nil;
  if (!f) { f = [[NSDateFormatter alloc] init]; [f setDateFormat:@"dd/MM/yy"]; }
  if (n <= 0) return [NSString stringWithFormat:WAT(@"visto alle %@"), [self clock:d]];
  if (n == 1) return [NSString stringWithFormat:WAT(@"visto ieri %@"), [self clock:d]];
  return [NSString stringWithFormat:WAT(@"visto %@ %@"), [f stringFromDate:d], [self clock:d]];
}

#pragma mark - Skeuomorphic helpers

// Speech bubble with a white X, used for "message not compatible" bubbles.
+ (UIImage *)unsupportedIcon {
  static UIImage *i = nil;
  if (i) return i;
  UIGraphicsBeginImageContextWithOptions(CGSizeMake(34, 32), NO, 0);
  CGContextRef c = UIGraphicsGetCurrentContext();
  UIBezierPath *p = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(1, 1, 32, 24) cornerRadius:4];
  [p moveToPoint:CGPointMake(7, 25)]; [p addLineToPoint:CGPointMake(6, 31)]; [p addLineToPoint:CGPointMake(15, 25)];
  CGContextSaveGState(c);
  [p addClip];
  [self fillRect:CGRectMake(0, 0, 34, 32) top:WA_RGB(104, 148, 204) bottom:WA_RGB(52, 100, 170)];
  CGContextRestoreGState(c);
  [WA_RGB(40, 80, 140) setStroke]; p.lineWidth = 1; [p stroke];
  [[UIColor whiteColor] setStroke];
  UIBezierPath *x = [UIBezierPath bezierPath];
  [x moveToPoint:CGPointMake(11, 7)]; [x addLineToPoint:CGPointMake(23, 19)];
  [x moveToPoint:CGPointMake(23, 7)]; [x addLineToPoint:CGPointMake(11, 19)];
  x.lineWidth = 3.4; x.lineCapStyle = kCGLineCapRound; [x stroke];
  UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
  UIGraphicsEndImageContext();
  i = img;
  return i;
}

// Glossy, stretchable rounded button background (green / red / blue / grey).
+ (UIImage *)glossyButtonTop:(UIColor *)top bottom:(UIColor *)bottom border:(UIColor *)border {
  CGFloat W = 30, H = 44;
  UIGraphicsBeginImageContextWithOptions(CGSizeMake(W, H), NO, 0);
  CGContextRef c = UIGraphicsGetCurrentContext();
  UIBezierPath *p = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(0.5, 0.5, W - 1, H - 1) cornerRadius:9];
  CGContextSaveGState(c);
  [p addClip];
  [self fillRect:CGRectMake(0, 0, W, H) top:top bottom:bottom];
  // No gloss baked into the stretchable image: a stretched gloss edge showed up as a white line. The gloss is a separate gradient layer (see glossyButton:).
  CGContextRestoreGState(c);
  [border setStroke]; p.lineWidth = 1; [p stroke];
  UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
  UIGraphicsEndImageContext();
  return [img resizableImageWithCapInsets:UIEdgeInsetsMake(12, 12, 12, 12) resizingMode:UIImageResizingModeStretch];
}

+ (UIButton *)glossyButton:(NSString *)title top:(UIColor *)top bottom:(UIColor *)bottom border:(UIColor *)border frame:(CGRect)f {
  UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
  b.frame = f;
  [b setBackgroundImage:[self glossyButtonTop:top bottom:bottom border:border] forState:UIControlStateNormal];
  [b setTitle:title forState:UIControlStateNormal];
  b.titleLabel.font = [UIFont boldSystemFontOfSize:[self fs:17]];
  b.titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
  b.titleLabel.shadowOffset = CGSizeMake(0, -1);
  [b setTitleShadowColor:[UIColor colorWithRed:0 green:0 blue:0 alpha:0.45] forState:UIControlStateNormal];
  [b setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
  b.contentEdgeInsets = UIEdgeInsetsMake(0, 10, 0, 10);
  WAGlossView *g = [[WAGlossView alloc] initWithFrame:CGRectMake(1, 1, f.size.width - 2, floorf((f.size.height - 2) / 2))];
  g.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
  g.userInteractionEnabled = NO;
  [b insertSubview:g atIndex:0];
  return b;
}

// Embossed "leather" panel used on the welcome / pairing screens.
+ (void)cardShadow:(UIView *)v {
  if (!v || ![self flatTheme] || [self darkTheme]) return;
  CALayer *l = v.layer; l.shadowColor = [[UIColor blackColor] CGColor]; l.shadowOpacity = 0.13f; l.shadowRadius = 10; l.shadowOffset = CGSizeMake(0, 3); l.masksToBounds = NO;
}
+ (UIImage *)panelImage {
  static UIImage *i = nil;
  if ([self flatTheme]) {
    static UIImage *fp = nil;
    if (!fp) { UIGraphicsBeginImageContextWithOptions(CGSizeMake(30, 30), NO, 0);
      UIBezierPath *q = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(0.5f, 0.5f, 29, 29) cornerRadius:10];
      [[self flatCell] setFill]; [q fill]; [[self flatLine] setStroke]; q.lineWidth = 0.7f; [q stroke];
      fp = [UIGraphicsGetImageFromCurrentImageContext() resizableImageWithCapInsets:UIEdgeInsetsMake(12, 12, 12, 12)]; UIGraphicsEndImageContext(); }
    return fp;
  }
  if (i) return i;
  CGFloat W = 40, H = 40;
  UIGraphicsBeginImageContextWithOptions(CGSizeMake(W, H), NO, 0);
  CGContextRef c = UIGraphicsGetCurrentContext();
  UIBezierPath *p = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(1, 1, W - 2, H - 2) cornerRadius:12];
  CGContextSaveGState(c);
  CGContextSetShadowWithColor(c, CGSizeMake(0, 2), 4, [[UIColor colorWithRed:0 green:0 blue:0 alpha:0.55] CGColor]);
  [WA_RGB(244, 241, 232) setFill];
  [p fill];
  CGContextRestoreGState(c);
  CGContextSaveGState(c);
  [p addClip];
  [self fillRect:CGRectMake(0, 0, W, H) top:WA_RGB(252, 250, 244) bottom:WA_RGB(226, 222, 210)];
  CGContextRestoreGState(c);
  [WA_RGB(120, 114, 100) setStroke]; p.lineWidth = 1; [p stroke];
  UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
  UIGraphicsEndImageContext();
  i = [img resizableImageWithCapInsets:UIEdgeInsetsMake(16, 16, 16, 16) resizingMode:UIImageResizingModeStretch];
  return i;
}

// Placeholder map tile (grid + roads + pin) while the real MapKit preview loads or when it cannot.
+ (UIImage *)mapPlaceholderSize:(CGSize)sz {
  UIGraphicsBeginImageContextWithOptions(sz, YES, 0);
  CGContextRef c = UIGraphicsGetCurrentContext();
  [WA_RGB(232, 228, 216) setFill]; CGContextFillRect(c, CGRectMake(0, 0, sz.width, sz.height));
  [WA_RGB(250, 248, 240) setStroke]; CGContextSetLineWidth(c, 6);
  for (CGFloat x = 20; x < sz.width; x += 58) { CGContextMoveToPoint(c, x, 0); CGContextAddLineToPoint(c, x + 18, sz.height); }
  for (CGFloat y = 24; y < sz.height; y += 44) { CGContextMoveToPoint(c, 0, y); CGContextAddLineToPoint(c, sz.width, y - 10); }
  CGContextStrokePath(c);
  CGFloat px = sz.width / 2, py = sz.height / 2;
  [WA_RGB(210, 56, 48) setFill];
  [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(px - 8, py - 26, 16, 16)] fill];
  UIBezierPath *t = [UIBezierPath bezierPath];
  [t moveToPoint:CGPointMake(px - 7, py - 14)]; [t addLineToPoint:CGPointMake(px, py)]; [t addLineToPoint:CGPointMake(px + 7, py - 14)];
  [t fill];
  [[UIColor whiteColor] setFill];
  [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(px - 3, py - 21, 6, 6)] fill];
  UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
  UIGraphicsEndImageContext();
  return img;
}
@end

#pragma mark - Emoji newer than iOS 6

BOOL gWARecording = NO;
static BOOL EmojiOK(UTF32Char cp) {
  if (cp >= 0x1F1E6 && cp <= 0x1F1FF) return YES;
  static CTFontRef f = NULL; static NSMutableDictionary *seen = nil; static dispatch_once_t once;
  dispatch_once(&once, ^{ f = CTFontCreateWithName(CFSTR("AppleColorEmoji"), 14, NULL); seen = [NSMutableDictionary dictionary]; });
  NSNumber *k = [NSNumber numberWithUnsignedInt:cp]; NSNumber *hit = [seen objectForKey:k]; if (hit) return [hit boolValue];
  UniChar ch[2]; CGGlyph g[2] = {0, 0};
  ch[0] = (UniChar)(0xD800 + ((cp - 0x10000) >> 10)); ch[1] = (UniChar)(0xDC00 + ((cp - 0x10000) & 0x3FF));
  BOOL ok = f ? (CTFontGetGlyphsForCharacters(f, ch, g, 2) && g[0] != 0) : YES;
  [seen setObject:[NSNumber numberWithBool:ok] forKey:k];
  return ok;
}
@implementation WAUI (Emoji)
+ (NSString *)emojiFix:(NSString *)s {
  NSUInteger n = [s length]; if (n < 2) return s;
  BOOL any = NO; NSUInteger i;
  for (i = 0; i < n; i++) { unichar ch = [s characterAtIndex:i]; if (ch >= 0xD83C && ch <= 0xD83E) { any = YES; break; } }
  if (!any) return s;
  static NSCache *cache = nil; static NSDictionary *map = nil; static dispatch_once_t once;
  dispatch_once(&once, ^{
    cache = [[NSCache alloc] init];
    map = [NSDictionary dictionaryWithObjectsAndKeys:
      @"\U0001F603", [NSNumber numberWithUnsignedInt:0x1F600], @"☺", [NSNumber numberWithUnsignedInt:0x1F642], @"\U0001F609", [NSNumber numberWithUnsignedInt:0x1F643],
      @"\U0001F612", [NSNumber numberWithUnsignedInt:0x1F644], @"\U0001F61E", [NSNumber numberWithUnsignedInt:0x1F641], @"\U0001F602", [NSNumber numberWithUnsignedInt:0x1F923],
      @"\U0001F60D", [NSNumber numberWithUnsignedInt:0x1F929], @"\U0001F60D", [NSNumber numberWithUnsignedInt:0x1F970], @"\U0001F622", [NSNumber numberWithUnsignedInt:0x1F972],
      @"\U0001F622", [NSNumber numberWithUnsignedInt:0x1F979], @"\U0001F622", [NSNumber numberWithUnsignedInt:0x1F97A], @"\U0001F60A", [NSNumber numberWithUnsignedInt:0x1F917],
      @"\U0001F610", [NSNumber numberWithUnsignedInt:0x1F914], @"\U0001F633", [NSNumber numberWithUnsignedInt:0x1F92D], @"\U0001F636", [NSNumber numberWithUnsignedInt:0x1F92B],
      @"\U0001F612", [NSNumber numberWithUnsignedInt:0x1F928], @"\U0001F610", [NSNumber numberWithUnsignedInt:0x1F9D0], @"\U0001F389", [NSNumber numberWithUnsignedInt:0x1F973],
      @"\U0001F635", [NSNumber numberWithUnsignedInt:0x1F974], @"\U0001F613", [NSNumber numberWithUnsignedInt:0x1F975], @"\U0001F628", [NSNumber numberWithUnsignedInt:0x1F976],
      @"\U0001F631", [NSNumber numberWithUnsignedInt:0x1F92F], @"\U0001F637", [NSNumber numberWithUnsignedInt:0x1F927], @"\U0001F637", [NSNumber numberWithUnsignedInt:0x1F912],
      @"\U0001F637", [NSNumber numberWithUnsignedInt:0x1F915], @"\U0001F60D", [NSNumber numberWithUnsignedInt:0x1F911], @"❤", [NSNumber numberWithUnsignedInt:0x1F90D],
      @"❤", [NSNumber numberWithUnsignedInt:0x1F90E], @"\U0001F49B", [NSNumber numberWithUnsignedInt:0x1F9E1], @"✌", [NSNumber numberWithUnsignedInt:0x1F91E],
      @"✌", [NSNumber numberWithUnsignedInt:0x1F91F], @"✌", [NSNumber numberWithUnsignedInt:0x1F918], @"\U0001F44D", [NSNumber numberWithUnsignedInt:0x1F919],
      @"\U0001F44F", [NSNumber numberWithUnsignedInt:0x1F91D], @"\U0001F44A", [NSNumber numberWithUnsignedInt:0x1F90C], @"\U0001F44C", [NSNumber numberWithUnsignedInt:0x1F90F],
      @"\U0001F605", [NSNumber numberWithUnsignedInt:0x1F972], @"\U0001F60F", [NSNumber numberWithUnsignedInt:0x1F978], @"\U0001F60E", [NSNumber numberWithUnsignedInt:0x1F920],
      @"\U0001F4A9", [NSNumber numberWithUnsignedInt:0x1F921], @"\U0001F60B", [NSNumber numberWithUnsignedInt:0x1F924], @"\U0001F60C", [NSNumber numberWithUnsignedInt:0x1F971],
      @"\U0001F40D", [NSNumber numberWithUnsignedInt:0x1F98E], @"\U0001F41B", [NSNumber numberWithUnsignedInt:0x1F997], @"\U0001F43A", [NSNumber numberWithUnsignedInt:0x1F98A],
      @"\U0001F431", [NSNumber numberWithUnsignedInt:0x1F981], @"\U0001F437", [NSNumber numberWithUnsignedInt:0x1F993], @"\U0001F34E", [NSNumber numberWithUnsignedInt:0x1F95D],
      @"\U0001F354", [NSNumber numberWithUnsignedInt:0x1F32F], @"\U0001F355", [NSNumber numberWithUnsignedInt:0x1F959], @"\U0001F37A", [NSNumber numberWithUnsignedInt:0x1F942],
      @"\U0001F37A", [NSNumber numberWithUnsignedInt:0x1F943], @"⚽", [NSNumber numberWithUnsignedInt:0x1F945], @"\U0001F3C6", [NSNumber numberWithUnsignedInt:0x1F947],
      @"\U0001F3C6", [NSNumber numberWithUnsignedInt:0x1F948], @"\U0001F3C6", [NSNumber numberWithUnsignedInt:0x1F949], @"\U0001F6AB", [NSNumber numberWithUnsignedInt:0x1F6D1],
      @"\U0001F697", [NSNumber numberWithUnsignedInt:0x1F6FB], @"\U0001F4A9", [NSNumber numberWithUnsignedInt:0x1F9A0], @"\U0001F4A1", [NSNumber numberWithUnsignedInt:0x1F9E0],
      nil];
  });
  NSString *hit = [cache objectForKey:s]; if (hit) return hit;
  NSMutableString *out = [NSMutableString stringWithCapacity:n];
  for (i = 0; i < n; i++) {
    unichar ch = [s characterAtIndex:i];
    if (ch >= 0xD83C && ch <= 0xD83E && i + 1 < n) {
      unichar lo = [s characterAtIndex:i + 1];
      if (lo >= 0xDC00 && lo <= 0xDFFF) {
        UTF32Char cp = 0x10000 + (((UTF32Char)ch - 0xD800) << 10) + ((UTF32Char)lo - 0xDC00); i++;
        if (cp >= 0x1F3FB && cp <= 0x1F3FF) continue;                       // skin tone modifiers show as squares: keep the base emoji only
        if (EmojiOK(cp)) { [out appendFormat:@"%C%C", ch, lo]; continue; }
        NSString *r = [map objectForKey:[NSNumber numberWithUnsignedInt:cp]];
        [out appendString:r ? r : @"❔"];
        continue;
      }
    }
    if (ch == 0x200D) continue;                                             // joiner of combined emoji: show the parts instead of a square
    [out appendFormat:@"%C", ch];
  }
  [cache setObject:out forKey:s];
  return out;
}
@end


#pragma mark - Classic iOS 6 look on iOS 7 and later
#import <objc/runtime.h>
#import <dlfcn.h>

// YES when UIKit would draw the flat iOS 7+ look for this app (the binary is declared as built with iOS 7+ SDK).
BOOL WAFlatUIKit(void) {
  static int r = -1;
  if (r >= 0) return r == 1;
  r = 0;
  if ([[[UIDevice currentDevice] systemVersion] floatValue] >= 7.0f) {
    typedef uint32_t (*SdkFn)(void);
    SdkFn f = (SdkFn)dlsym(RTLD_DEFAULT, "dyld_get_program_sdk_version");
    r = (!f || f() >= 0x00070000) ? 1 : 0;       // if the binary says "built with SDK 6.x", UIKit already keeps the iOS 6 look
  }
  return r == 1;
}

@interface UINavigationBar (WAClassic)
- (void)wa_setTintColor:(UIColor *)c;
@end
@implementation UINavigationBar (WAClassic)
// After the swap this is setTintColor:. The app always passed the bar colour (iOS 6 meaning): use it as bar colour and keep buttons/titles white.
- (void)wa_setTintColor:(UIColor *)c {
  [self wa_setTintColor:[UIColor whiteColor]];
  if (c) self.barTintColor = c;
  self.translucent = NO;
}
@end


@interface UIFont (WAClassic)
+ (UIFont *)wa_systemFontOfSize:(CGFloat)s;
+ (UIFont *)wa_boldSystemFontOfSize:(CGFloat)s;
+ (UIFont *)wa_italicSystemFontOfSize:(CGFloat)s;
@end
@implementation UIFont (WAClassic)
// iOS 7+ system font is Helvetica Neue (wider); iOS 6 used Helvetica. Use Helvetica so the layouts keep their iOS 6 widths.
+ (UIFont *)wa_systemFontOfSize:(CGFloat)s { UIFont *f = [UIFont fontWithName:@"Helvetica" size:s]; return f ? f : [self wa_systemFontOfSize:s]; }
+ (UIFont *)wa_boldSystemFontOfSize:(CGFloat)s { UIFont *f = [UIFont fontWithName:@"Helvetica-Bold" size:s]; return f ? f : [self wa_boldSystemFontOfSize:s]; }
+ (UIFont *)wa_italicSystemFontOfSize:(CGFloat)s { UIFont *f = [UIFont fontWithName:@"Helvetica-Oblique" size:s]; return f ? f : [self wa_italicSystemFontOfSize:s]; }
@end


@interface UILabel (WAClassic)
- (void)wa_setFont:(UIFont *)f;
@end
@interface UITableViewCell (WAClassic)
- (void)wa_layoutSubviews;
@end
@implementation UITableViewCell (WAClassic)
// iOS 7+ lays standard cells out tighter than iOS 6 (text glued to the icon, value glued to the arrow): restore the iOS 6 spacing.
- (void)wa_layoutSubviews {
  [self wa_layoutSubviews];
  if ([self class] != [UITableViewCell class]) return;          // custom cells lay themselves out (and must not get unused standard labels created)
  UILabel *tl = self.textLabel;
  if (self.imageView.image && self.imageView.frame.size.width > 1 && [tl.text length]) {
    CGFloat want = CGRectGetMaxX(self.imageView.frame) + 10; CGRect tr = tl.frame;
    if (tr.origin.x < want) { tr.origin.x = want; CGFloat room = self.contentView.bounds.size.width - want - 8; if (tr.size.width > room) tr.size.width = MAX(20, room); tl.frame = tr; }
  }
  UILabel *dl = self.detailTextLabel;
  if ([dl.text length] && dl.frame.size.width > 1) {
    CGFloat lim = self.contentView.bounds.size.width - 10, mx = CGRectGetMaxX(dl.frame);
    if (mx > lim) { CGRect dr = dl.frame; dr.origin.x -= (mx - lim); dl.frame = dr; if (CGRectGetMaxX(tl.frame) > dr.origin.x - 4 && [tl.text length]) { CGRect tr = tl.frame; tr.size.width = MAX(20, dr.origin.x - 4 - tr.origin.x); tl.frame = tr; } }
  }
}
@end
@implementation UILabel (WAClassic)
// UIKit sets Helvetica Neue on its own labels (table cells, buttons): map it to Helvetica, same size and weight, as on iOS 6.
- (void)wa_setFont:(UIFont *)f {
  if (f) {
    NSString *n = f.fontName;
    if ([n hasPrefix:@"HelveticaNeue"] || [n hasPrefix:@".HelveticaNeue"] || [n hasPrefix:@".SFUI"] || [n hasPrefix:@"SFUI"]) {
      BOOL b = [n rangeOfString:@"Bold" options:NSCaseInsensitiveSearch].location != NSNotFound;
      UIFont *h = [UIFont fontWithName:(b ? @"Helvetica-Bold" : @"Helvetica") size:f.pointSize];
      if (h) f = h;
    }
  }
  [self wa_setFont:f];
}
@end

static void WASwapClass(SEL a, SEL b) {
  Method m1 = class_getClassMethod([UIFont class], a), m2 = class_getClassMethod([UIFont class], b);
  if (m1 && m2) method_exchangeImplementations(m1, m2);
}

// iOS 7 theme: grouped tables become full-width rows on a flat page (the iOS 6 rounded "cards" are removed); in the dark theme every white row turns dark.
static BOOL WAIsLightColor(UIColor *c) {                                   // nil / white / near-white (the default cell colour of iOS 6)
  if (!c) return YES;
  CGColorRef r = c.CGColor; size_t n = CGColorGetNumberOfComponents(r); const CGFloat *k = CGColorGetComponents(r);
  if (CGColorGetAlpha(r) < 0.05f) return NO;
  if (n >= 3) return k[0] > 0.9f && k[1] > 0.9f && k[2] > 0.9f;
  return n >= 1 && k[0] > 0.9f;
}
@interface UITableViewCell (WAFlat)
- (void)wa_setFrame:(CGRect)f;
- (void)wa_flatLayoutSubviews;
- (void)wa_flatRestyle;
@end
@implementation UITableViewCell (WAFlat)
- (void)wa_flatRestyle {
  if (![WAUI flatTheme]) return;
  UIView *v = self.superview;
  while (v && ![v isKindOfClass:[UITableView class]]) v = v.superview;
  UITableView *t = (UITableView *)v;
  if (!t) return;
  BOOL dark = [WAUI darkTheme];
  if (t.style == UITableViewStyleGrouped) {
    if (t.backgroundView || ![t.backgroundColor isEqual:[WAUI flatBackground]]) { t.backgroundView = nil; t.backgroundColor = [WAUI flatBackground]; t.separatorColor = [WAUI flatLine]; }
    if (self.backgroundView.tag != 7771) {
      UIView *bv = self.backgroundView; NSString *cn = bv ? NSStringFromClass([bv class]) : nil;
      if (!bv || [cn hasPrefix:@"UIGroup"] || [cn hasPrefix:@"UITableViewCell"] || [cn hasPrefix:@"_UI"]) {
        UIColor *bc = self.backgroundColor; BOOL own = bc && CGColorGetAlpha(bc.CGColor) > 0.01f && !WAIsLightColor(bc) && ![bc isEqual:[WAUI flatCell]];
        CGSize sz = self.bounds.size;
        UIView *w = [[UIView alloc] initWithFrame:CGRectMake(0, 0, sz.width, sz.height)]; w.tag = 7771;
        w.backgroundColor = own ? bc : [WAUI flatCell]; w.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        UIView *hl = [[UIView alloc] initWithFrame:CGRectMake(15, sz.height - 0.5f, sz.width - 15, 0.5f)]; hl.backgroundColor = [WAUI flatLine];
        hl.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleTopMargin; [w addSubview:hl];
        self.backgroundView = w;
        UIView *sel = [[UIView alloc] initWithFrame:CGRectZero]; sel.backgroundColor = [WAUI flatSelected]; self.selectedBackgroundView = sel;
      }
    }
    if (dark && self.backgroundColor && WAIsLightColor(self.backgroundColor)) self.backgroundColor = [UIColor clearColor];
  } else if (dark) {                                                   // plain tables (Status, Starred...): the default white rows and page turn dark
    if (WAIsLightColor(t.backgroundColor)) t.backgroundColor = [WAUI flatBackground];
    if (WAIsLightColor(self.backgroundColor) && self.backgroundView.tag != 7771) self.backgroundColor = [WAUI flatCell];
    if (t.separatorStyle != UITableViewCellSeparatorStyleNone && ![t.separatorColor isEqual:[WAUI flatLine]]) t.separatorColor = [WAUI flatLine];
  }
  if (dark) {                                                          // default (dark) row text → white on the dark page
    CGFloat w = 1, a = 1; UIColor *tc = self.textLabel.textColor;
    if (tc && [tc getWhite:&w alpha:&a] && w < 0.45f) self.textLabel.textColor = [UIColor whiteColor];
    tc = self.detailTextLabel.textColor; if (tc && [tc getWhite:&w alpha:&a] && w < 0.2f) self.detailTextLabel.textColor = [UIColor whiteColor];
  }
}
- (void)wa_setFrame:(CGRect)f {
  UIView *v = self.superview;
  while (v && ![v isKindOfClass:[UITableView class]]) v = v.superview;
  UITableView *t = (UITableView *)v;
  if (t && t.style == UITableViewStyleGrouped && [WAUI flatTheme]) { f.origin.x = 0; f.size.width = t.bounds.size.width; }
  [self wa_setFrame:f];
  [self wa_flatRestyle];
}
- (void)wa_flatLayoutSubviews {                                         // UIKit may put its own row background back after the frame is set: look again after every layout
  [self wa_flatLayoutSubviews];
  if (![WAUI flatTheme]) return;
  UIView *v = self.superview;
  while (v && ![v isKindOfClass:[UITableView class]]) v = v.superview;
  UITableView *t = (UITableView *)v;
  if (t && t.style == UITableViewStyleGrouped) {
    CGRect f = self.frame; CGFloat w = t.bounds.size.width;
    if (fabsf((float)f.origin.x) > 0.5f || fabsf((float)(f.size.width - w)) > 0.5f) { f.origin.x = 0; f.size.width = w; self.frame = f; }
  }
  [self wa_flatRestyle];
}
@end
static void WASwizzleSafe(Class c, SEL orig, SEL repl) {            // add/exchange on this class only, never on a superclass
  Method om = class_getInstanceMethod(c, orig), rm = class_getInstanceMethod(c, repl);
  if (!om || !rm) return;
  if (class_addMethod(c, orig, method_getImplementation(rm), method_getTypeEncoding(rm))) class_replaceMethod(c, repl, method_getImplementation(om), method_getTypeEncoding(om));
  else method_exchangeImplementations(om, rm);
}
void WAInstallFlatTables(void) {
  static BOOL done = NO; if (done || ![WAUI flatTheme]) return; done = YES;
  WASwizzleSafe([UITableViewCell class], @selector(setFrame:), @selector(wa_setFrame:));
  WASwizzleSafe([UITableViewCell class], @selector(layoutSubviews), @selector(wa_flatLayoutSubviews));
}

void WAInstallClassicLook(void) {
  if ([[[UIDevice currentDevice] systemVersion] floatValue] >= 7.0f) {   // same text size as iOS 6
    WASwapClass(@selector(systemFontOfSize:), @selector(wa_systemFontOfSize:));
    WASwapClass(@selector(boldSystemFontOfSize:), @selector(wa_boldSystemFontOfSize:));
    WASwapClass(@selector(italicSystemFontOfSize:), @selector(wa_italicSystemFontOfSize:));
    { Method c1 = class_getInstanceMethod([UITableViewCell class], @selector(layoutSubviews)), c2 = class_getInstanceMethod([UITableViewCell class], @selector(wa_layoutSubviews)); if (c1 && c2) method_exchangeImplementations(c1, c2); }
    { Method l1 = class_getInstanceMethod([UILabel class], @selector(setFont:)), l2 = class_getInstanceMethod([UILabel class], @selector(wa_setFont:)); if (l1 && l2) method_exchangeImplementations(l1, l2); }
  }
  if (!WAFlatUIKit()) return;
  Method a = class_getInstanceMethod([UINavigationBar class], @selector(setTintColor:));
  Method b = class_getInstanceMethod([UINavigationBar class], @selector(wa_setTintColor:));
  if (a && b) method_exchangeImplementations(a, b);
  UIColor *tint = [WAUI navTint];
  UINavigationBar *nb = [UINavigationBar appearance];
  [nb setBarTintColor:tint]; [nb setTranslucent:NO];
  [nb setTitleTextAttributes:[NSDictionary dictionaryWithObject:[UIColor whiteColor] forKey:NSForegroundColorAttributeName]];
  UIToolbar *tb = [UIToolbar appearance];
  [tb setBarTintColor:tint]; [tb setTintColor:[UIColor whiteColor]]; [tb setTranslucent:NO];
  [[UISearchBar appearance] setBarTintColor:tint];
  UITabBar *tab = [UITabBar appearance];
  [tab setBarTintColor:[UIColor colorWithWhite:0.1f alpha:1]]; [tab setTintColor:[UIColor colorWithRed:0.25f green:0.62f blue:1 alpha:1]]; [tab setTranslucent:NO];
  [[UIApplication sharedApplication] setStatusBarStyle:UIStatusBarStyleLightContent];
}
