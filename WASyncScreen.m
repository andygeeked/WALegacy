// Copyright (c) 2026 AndyOldTech (andygeeked). All Rights Reserved.
#import "WASyncScreen.h"
#import "WAUI.h"
#import "WAIcons.h"
#import <QuartzCore/QuartzCore.h>
#import "SettingsViewControllers.h"

#pragma mark - animated phone -> cloud icons

@interface WASyncIcons : UIView
@property (nonatomic, assign) BOOL paused;       // stops redrawing (while the "Personalizza" screen covers this one)
@end
@implementation WASyncIcons {
  NSTimer *_t; CFTimeInterval _t0; UIImage *_cloudImg;
}
@synthesize paused;
- (void)didMoveToWindow {
  [super didMoveToWindow];
  [_t invalidate]; _t = nil;
  if (self.window && !self.hidden) { _t0 = CACurrentMediaTime(); _t = [NSTimer timerWithTimeInterval:1.0 / 12.0 target:self selector:@selector(tick) userInfo:nil repeats:YES]; [[NSRunLoop mainRunLoop] addTimer:_t forMode:NSRunLoopCommonModes]; }
}
- (void)setHidden:(BOOL)h { [super setHidden:h]; if (h) { [_t invalidate]; _t = nil; } else [self didMoveToWindow]; }
- (void)setPaused:(BOOL)p { paused = p; if (!p) [self setNeedsDisplay]; }
- (void)tick { if (!paused) [self setNeedsDisplay]; }
- (void)dealloc { [_t invalidate]; }
// Cloud like the reference artwork: pure white, soft shadow, flat rounded bottom. Built from separate round shapes that are filled one by one
// (a single combined path left holes where the shapes overlap, which showed as a dark cloud).
static NSArray *CloudShapes(CGFloat ox, CGFloat oy) {
  return [NSArray arrayWithObjects:
    [UIBezierPath bezierPathWithRoundedRect:CGRectMake(ox, oy + 36, 118, 35.4) cornerRadius:17.7],
    [UIBezierPath bezierPathWithOvalInRect:CGRectMake(ox + 29 - 14, oy + 29 - 14, 28, 28)],
    [UIBezierPath bezierPathWithOvalInRect:CGRectMake(ox + 70 - 31, oy, 62, 62)],
    [UIBezierPath bezierPathWithOvalInRect:CGRectMake(ox + 94 - 22.5, oy + 45 - 22.5, 45, 45)], nil];
}
- (UIImage *)cloudImage {
  if (_cloudImg) return _cloudImg;
  UIGraphicsBeginImageContextWithOptions(CGSizeMake(134, 86), NO, 0);
  CGContextRef c = UIGraphicsGetCurrentContext();
  NSArray *sh = CloudShapes(8, 5);
  UIBezierPath *pth;
  if ([WAUI flatTheme]) {                                   // iOS 7: a flat single-colour cloud
    [WA_RGB(52, 199, 89) setFill]; for (pth in sh) [pth fill];
    _cloudImg = UIGraphicsGetImageFromCurrentImageContext(); UIGraphicsEndImageContext();
    return _cloudImg;
  }
  CGContextSaveGState(c);                                   // pass 1: soft shadow under the whole cloud
  CGContextSetShadowWithColor(c, CGSizeMake(0, 2), 4.5, [[UIColor colorWithRed:0.03 green:0.05 blue:0.08 alpha:0.55] CGColor]);
  [[UIColor whiteColor] setFill];
  for (pth in sh) [pth fill];
  CGContextRestoreGState(c);
  [[UIColor whiteColor] setFill];                           // pass 2: plain white over every shadow smudge inside the cloud
  for (pth in sh) [pth fill];
  for (pth in sh) {                                 // pass 3: very light cool shade towards the bottom
    CGContextSaveGState(c); [pth addClip];
    [WAUI fillRect:CGRectMake(0, 5, 134, 72) top:[UIColor colorWithWhite:1 alpha:1] bottom:[UIColor colorWithRed:0.90 green:0.92 blue:0.95 alpha:1]];
    CGContextRestoreGState(c);
  }
  _cloudImg = UIGraphicsGetImageFromCurrentImageContext(); UIGraphicsEndImageContext();
  return _cloudImg;
}
- (void)drawRect:(CGRect)r {
  CGContextRef c = UIGraphicsGetCurrentContext();
  CFTimeInterval now = CACurrentMediaTime() - _t0;
  BOOL pad = (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad);
  CGFloat k = self.bounds.size.width / 300.0;
  CGContextScaleCTM(c, k, k);
  // device: clean white outline as in the reference (iPhone 4 style on iPhone, plain iPad outline on iPad)
  UIColor *line = [WAUI flatTheme] ? WA_RGB(52, 199, 89) : [UIColor colorWithRed:0.97 green:0.98 blue:0.99 alpha:1];
  [line setStroke]; [line setFill];
  CGFloat wx, cloudX;
  if (pad) {
    UIBezierPath *body = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(16, 12, 92, 126) cornerRadius:9]; body.lineWidth = 2.8; [body stroke];
    UIBezierPath *scr = [UIBezierPath bezierPathWithRect:CGRectMake(25, 26, 74, 92)]; scr.lineWidth = 1.5; [scr stroke];
    [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(60, 17.5, 4, 4)] fill];
    UIBezierPath *home = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(56, 122, 12, 12)]; home.lineWidth = 2; [home stroke];
    wx = 120; cloudX = 164;
  } else {
    CGFloat px = 28, py = 12, pw = 70, ph = 130;
    UIBezierPath *body = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(px, py, pw, ph) cornerRadius:12]; body.lineWidth = 2.8; [body stroke];
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(px + pw * 0.64, py - 3, pw * 0.2, 3.4) cornerRadius:1.2] fill];                       // power button
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(px - 2.6, py + ph * 0.15, 2.4, 5) cornerRadius:1] fill];                            // mute switch + volume keys
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(px - 2.6, py + ph * 0.23, 2.4, 8) cornerRadius:1] fill];
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(px - 2.6, py + ph * 0.33, 2.4, 8) cornerRadius:1] fill];
    [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(px + pw * 0.33 - 1.7, py + ph * 0.095 - 1.7, 3.4, 3.4)] fill];                     // camera dot
    UIBezierPath *ear = [UIBezierPath bezierPath]; [ear moveToPoint:CGPointMake(px + pw * 0.43, py + ph * 0.095)]; [ear addLineToPoint:CGPointMake(px + pw * 0.60, py + ph * 0.095)];
    ear.lineWidth = 2.4; ear.lineCapStyle = kCGLineCapRound; [ear stroke];                                                               // speaker
    UIBezierPath *scr = [UIBezierPath bezierPathWithRect:CGRectMake(px + pw * 0.095, py + ph * 0.17, pw * 0.81, ph * 0.63)]; scr.lineWidth = 1.5; [scr stroke];
    UIBezierPath *home = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(px + pw / 2 - 5.6, py + ph * 0.905 - 5.6, 11.2, 11.2)]; home.lineWidth = 2; [home stroke];
    wx = 111; cloudX = 155;
  }
  // signal: three arcs lighting up one after the other, opening towards the cloud
  CGFloat ph0 = fmod(now * 1.1, 1.0), th = 0.82, cy = 76;
  CGPoint o = CGPointMake(wx - 11 * cos(th), cy);
  for (int i = 0; i < 3; i++) {
    CGFloat a = 0.32 + 0.68 * MAX(0, 1 - fabs(ph0 * 4 - (i + 1)) * 0.9);
    UIBezierPath *arc = [UIBezierPath bezierPathWithArcCenter:o radius:11 + i * 10.25 startAngle:-th endAngle:th clockwise:YES];
    arc.lineWidth = 3.3; arc.lineCapStyle = kCGLineCapRound;
    [([WAUI flatTheme] ? [WA_RGB(52, 199, 89) colorWithAlphaComponent:a] : [UIColor colorWithRed:0.93 green:0.96 blue:0.98 alpha:a]) setStroke]; [arc stroke];
  }
  // cloud (cached image, gentle breathing)
  CGFloat br = 1.0 + 0.02 * sin(now * 2.6);
  CGRect cr = CGRectMake(cloudX - 8, cy - 35.7 - 5, 134, 86);
  CGContextSaveGState(c);
  CGContextTranslateCTM(c, CGRectGetMidX(cr), CGRectGetMidY(cr)); CGContextScaleCTM(c, br, br); CGContextTranslateCTM(c, -CGRectGetMidX(cr), -CGRectGetMidY(cr));
  [[self cloudImage] drawInRect:cr];
  CGContextRestoreGState(c);
}
@end

#pragma mark - screen

// Feature slideshow shared by the iPad pairing page and the iPad sync screen: {title, text, WAIcons row icon}.
NSArray *WALatestNewsSlide(void);
static NSArray *WAFeatureSlidesBase(void);
NSArray *WAFeatureSlides(void) {
  NSArray *news = WALatestNewsSlide();
  NSMutableArray *all = [NSMutableArray array]; if (news) [all addObject:news];
  [all addObjectsFromArray:WAFeatureSlidesBase()];
  return all;
}
static NSArray *WAFeatureSlidesBase(void) {
  return [NSArray arrayWithObjects:
    [NSArray arrayWithObjects:WAT(@"Chat e gruppi"), WAT(@"Messaggi, risposte, modifiche, reazioni e link. Nei gruppi vedi chi ha letto ogni messaggio. Scorri a destra per rispondere, a sinistra per eliminare."), [NSNumber numberWithInt:1], nil],
    [NSArray arrayWithObjects:WAT(@"Foto, video e vocali"), WAT(@"Invia foto e album, registra note vocali, condividi posizione e contatti. Le foto si vedono anche dopo ore offline."), [NSNumber numberWithInt:3], nil],
    [NSArray arrayWithObjects:WAT(@"Stati"), WAT(@"Guarda foto e video degli stati dei tuoi amici e pubblica i tuoi: ogni foto \u00e8 in formato 3:4, uguale per tutti."), [NSNumber numberWithInt:2], nil],
    [NSArray arrayWithObjects:WAT(@"Sondaggi"), WAT(@"Crea un sondaggio con fino a 8 opzioni: gli altri votano toccando e vedi le barre dei voti in tempo reale."), [NSNumber numberWithInt:10], nil],
    [NSArray arrayWithObjects:WAT(@"Dispositivi collegati"), WAT(@"In Impostazioni vedi i dispositivi collegati al tuo account e puoi scollegarli. Aspetto, sfondi e colori sono personalizzabili."), [NSNumber numberWithInt:9], nil],
    nil];
}



@implementation WASyncScreenView {
  UILabel *_title, *_body, *_bold, *_detail; WASyncIcons *_icons; UIActivityIndicatorView *_spin;
  UINavigationBar *_nb;      // the same real navigation bar as the "Scan QR" page
  UIButton *_setup;
  UIImageView *_fCard; UILabel *_fHead, *_fTitle, *_fBody; UIView *_fBadge; UIImageView *_fIcon, *_fRing; UIPageControl *_fDots; NSTimer *_fTimer; int _fIdx;
  CAGradientLayer *_badgeGrad, *_badgeGloss;
}
@synthesize showsTitleBar;

static UILabel *L(CGFloat sz, BOOL bold, UIColor *col) {
  UILabel *l = [[UILabel alloc] init]; l.backgroundColor = [UIColor clearColor]; l.textAlignment = NSTextAlignmentCenter; l.numberOfLines = 0;
  l.font = bold ? [UIFont boldSystemFontOfSize:sz] : [UIFont systemFontOfSize:sz]; l.textColor = col;
  if (![WAUI flatTheme]) { l.shadowColor = [UIColor colorWithWhite:0 alpha:0.6]; l.shadowOffset = CGSizeMake(0, -1); } return l;
}
- (id)initWithFrame:(CGRect)f {
  self = [super initWithFrame:f];
  if (self) {
    self.opaque = YES; self.contentMode = UIViewContentModeRedraw;
    _icons = [[WASyncIcons alloc] init]; _icons.backgroundColor = [UIColor clearColor]; [self addSubview:_icons];
    _body = L(15, NO, [WAUI flatTheme] ? [WAUI flatSub] : [UIColor colorWithRed:0.82 green:0.87 blue:0.91 alpha:1]);
    _body.text = WAT(@"Stiamo sincronizzando i tuoi dati WhatsApp con il server. Potrebbe richiedere qualche minuto e va fatto una sola volta.");
    _bold = L(15, YES, [WAUI flatTheme] ? [WAUI flatText] : [UIColor whiteColor]); _bold.text = WAT(@"Al termine vedrai le tue chat.");
    _detail = L(15, YES, [WAUI flatTheme] ? [WAUI flatBlue] : [UIColor colorWithRed:0.62 green:0.80 blue:1 alpha:1]);
    _title = L(19, YES, [WAUI flatTheme] ? [WAUI flatText] : [UIColor whiteColor]); _title.text = WAT(@"Sincronizzazione server…"); _title.numberOfLines = 1; _title.hidden = YES;
    _spin = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:([WAUI flatTheme] && ![WAUI darkTheme]) ? UIActivityIndicatorViewStyleGray : UIActivityIndicatorViewStyleWhite];
    for (UIView *v in [NSArray arrayWithObjects:_body, _bold, _detail, _title, _spin, nil]) [self addSubview:v];
    [_spin startAnimating];
    [self buildSetup];
    {
      _fCard = [[UIImageView alloc] initWithImage:[WAUI panelImage]]; _fCard.hidden = YES; [self addSubview:_fCard]; [WAUI cardShadow:_fCard];
      _fHead = L(24, YES, [WAUI flatTheme] ? [WAUI flatText] : [UIColor colorWithRed:0.16 green:0.18 blue:0.23 alpha:1]); _fHead.text = WAT(@"Mentre aspetti\u2026"); _fHead.shadowColor = [UIColor clearColor]; [_fCard addSubview:_fHead];
      _fBadge = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 76, 76)]; _fBadge.backgroundColor = [UIColor clearColor]; _fBadge.layer.cornerRadius = 38;
      if (![WAUI flatTheme]) { _fBadge.layer.shadowColor = [UIColor blackColor].CGColor; _fBadge.layer.shadowOpacity = 0.35; _fBadge.layer.shadowOffset = CGSizeMake(0, 2); _fBadge.layer.shadowRadius = 3; }
      [_fCard addSubview:_fBadge];
      _badgeGrad = [CAGradientLayer layer]; _badgeGrad.colors = [NSArray arrayWithObjects:(id)[UIColor colorWithRed:0.48 green:0.84 blue:0.42 alpha:1].CGColor, (id)[UIColor colorWithRed:0.12 green:0.55 blue:0.19 alpha:1].CGColor, nil];
      [_fBadge.layer addSublayer:_badgeGrad];
      _badgeGloss = [CAGradientLayer layer]; _badgeGloss.colors = [NSArray arrayWithObjects:(id)[UIColor colorWithWhite:1 alpha:0.55].CGColor, (id)[UIColor colorWithWhite:1 alpha:0.05].CGColor, nil];
      if ([WAUI flatTheme]) { _badgeGrad.colors = [NSArray arrayWithObjects:(id)WA_RGB(52, 199, 89).CGColor, (id)WA_RGB(52, 199, 89).CGColor, nil]; } else [_fBadge.layer addSublayer:_badgeGloss];
      _fIcon = [[UIImageView alloc] initWithFrame:CGRectMake(23, 23, 30, 30)]; [_fBadge addSubview:_fIcon];
      _fRing = [[UIImageView alloc] initWithFrame:CGRectMake(0, 0, 76, 76)]; _fRing.userInteractionEnabled = NO; [_fBadge addSubview:_fRing];   // metallic bezel around the icon
      _fTitle = L(20, YES, [WAUI flatTheme] ? [WAUI flatText] : [UIColor colorWithRed:0.16 green:0.18 blue:0.23 alpha:1]); _fTitle.shadowColor = [UIColor clearColor]; [_fCard addSubview:_fTitle];
      _fBody = L(16, NO, [WAUI flatTheme] ? [WAUI flatSub] : [UIColor colorWithRed:0.27 green:0.31 blue:0.36 alpha:1]); _fBody.shadowColor = [UIColor clearColor]; [_fCard addSubview:_fBody];
      _fDots = [[UIPageControl alloc] initWithFrame:CGRectMake(0, 0, 200, 20)]; _fDots.numberOfPages = (NSInteger)[WAFeatureSlides() count]; _fDots.userInteractionEnabled = NO;
      if ([_fDots respondsToSelector:@selector(setPageIndicatorTintColor:)]) { _fDots.pageIndicatorTintColor = [UIColor colorWithWhite:0.78 alpha:1]; _fDots.currentPageIndicatorTintColor = [UIColor colorWithRed:0.20 green:0.63 blue:0.27 alpha:1]; }
      [_fCard addSubview:_fDots];
      [self styleBadge:76];
      _fIdx = -1; [self slideTick:NO];
    }
  }
  return self;
}

#pragma mark mini setup: one button opens the "Personalizza" screen (live preview, colours, bubble style)

void WACustomizeWarmUp(void);
- (void)buildSetup {
  WACustomizeWarmUp();
  _setup = [UIButton buttonWithType:UIButtonTypeCustom]; _setup.backgroundColor = [WAUI flatTheme] ? [WAUI flatField] : [UIColor colorWithWhite:1 alpha:0.14];
  _setup.layer.cornerRadius = 10; _setup.layer.borderWidth = 1; _setup.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.55].CGColor;
  _setup.titleLabel.font = [UIFont boldSystemFontOfSize:16]; _setup.titleLabel.adjustsFontSizeToFitWidth = YES; _setup.titleLabel.minimumFontSize = 11; _setup.titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
  _setup.contentEdgeInsets = UIEdgeInsetsMake(0, 14, 0, 14); _setup.layer.shadowColor = [UIColor blackColor].CGColor; _setup.layer.shadowOpacity = 0.35; _setup.layer.shadowOffset = CGSizeMake(0, 2); _setup.layer.shadowRadius = 4; [_setup setTitle:WAT(@"Personalizza intanto i colori \u203a") forState:UIControlStateNormal];
  [_setup setTitleColor:[WAUI flatTheme] ? [WAUI flatBlue] : [UIColor whiteColor] forState:UIControlStateNormal]; [_setup setTitleColor:[WAUI flatTheme] ? [[WAUI flatBlue] colorWithAlphaComponent:0.5f] : [UIColor colorWithWhite:1 alpha:0.6] forState:UIControlStateHighlighted];
  if ([WAUI flatTheme]) { _setup.layer.borderWidth = 0; _setup.layer.shadowOpacity = 0; }
  [_setup addTarget:self action:@selector(openCustomize) forControlEvents:UIControlEventTouchUpInside]; [self addSubview:_setup];
}
- (void)customizeClosed { _icons.paused = NO; [[NSNotificationCenter defaultCenter] removeObserver:self name:@"WACustomizeClosed" object:nil]; }
- (void)openCustomize {
  _icons.paused = YES;                                          // nothing animates behind the modal screen: the transition and the colour taps stay smooth
  [[NSNotificationCenter defaultCenter] removeObserver:self name:@"WACustomizeClosed" object:nil];
  [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(customizeClosed) name:@"WACustomizeClosed" object:nil];
  UIViewController *top = [UIApplication sharedApplication].keyWindow.rootViewController;
  while (top.presentedViewController) top = top.presentedViewController;
  UINavigationController *nc = [[UINavigationController alloc] initWithRootViewController:[[WACustomizeViewController alloc] init]];
  nc.navigationBar.tintColor = [WAUI navTint];
  if (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad) nc.modalPresentationStyle = UIModalPresentationFormSheet;
  [top presentViewController:nc animated:YES completion:nil];
}

- (void)slideTick:(BOOL)animated {
  if (!_fCard) return;
  NSArray *sl = WAFeatureSlides(); _fIdx = (_fIdx + 1) % (int)[sl count];
  NSArray *s = [sl objectAtIndex:_fIdx];
  void (^apply)(void) = ^{ _fTitle.text = [s objectAtIndex:0]; _fBody.text = [s objectAtIndex:1]; _fDots.currentPage = _fIdx; _fIcon.image = [WAIcons rowIcon:[[s objectAtIndex:2] intValue]]; [self setNeedsLayout]; };
  if (animated) [UIView transitionWithView:_fCard duration:0.35 options:UIViewAnimationOptionTransitionCrossDissolve | UIViewAnimationOptionAllowUserInteraction animations:apply completion:nil];
  else apply();
}
- (void)slideTimer { [self slideTick:YES]; }
- (void)didMoveToWindow {
  [super didMoveToWindow];
  [self setNeedsLayout]; [self setNeedsDisplay];          // the status strip depends on where the view sits in the window
  [_fTimer invalidate]; _fTimer = nil;
  if (_fCard && self.window && !self.hidden) _fTimer = [NSTimer scheduledTimerWithTimeInterval:5.0 target:self selector:@selector(slideTimer) userInfo:nil repeats:YES];
}
// Height of the black status strip this view has to paint itself: 20 when it starts at the very top of the window, 0 when it sits below the status bar.
- (CGFloat)statusStrip { if (!self.window) return 0; CGPoint pt = [self convertPoint:CGPointZero toView:nil]; return pt.y < 10 ? 20 : 0; }
- (void)setShowsTitleBar:(BOOL)s {
  showsTitleBar = s; _title.hidden = YES;
  if (s && !_nb) {
    _nb = [[UINavigationBar alloc] initWithFrame:CGRectMake(0, 0, self.bounds.size.width, 44)];
    _nb.autoresizingMask = UIViewAutoresizingFlexibleWidth; _nb.tintColor = WA_RGB(51, 54, 60);          // same colour as the "Scan QR" bar
    if ([WAUI flatTheme]) [WAUI styleNavBar:_nb];
    [_nb pushNavigationItem:[[UINavigationItem alloc] initWithTitle:WAT(@"Sincronizzazione server\u2026")] animated:NO];
    [self addSubview:_nb];
  }
  _nb.hidden = !s; [self setNeedsDisplay]; [self setNeedsLayout];
}
- (void)setDetail:(NSString *)t { _detail.text = t; [self setNeedsLayout]; }
- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; }
- (void)setHidden:(BOOL)h { [super setHidden:h]; if (h) { [_spin stopAnimating]; [_fTimer invalidate]; _fTimer = nil; } else { [_spin startAnimating]; [self didMoveToWindow]; } }

static UIFont *WAF(CGFloat sz, BOOL bold) { return bold ? [UIFont boldSystemFontOfSize:sz] : [UIFont systemFontOfSize:sz]; }
static CGFloat WAH(NSString *t, UIFont *f, CGFloat w) {
  if (![t length]) return 0;
  return ceilf([t sizeWithFont:f constrainedToSize:CGSizeMake(w, 600) lineBreakMode:NSLineBreakByWordWrapping].height);
}

- (void)styleBadge:(CGFloat)d {
  [CATransaction begin]; [CATransaction setDisableActions:YES];
  _badgeGrad.frame = CGRectMake(0, 0, d, d); _badgeGrad.cornerRadius = d / 2;
  _badgeGloss.frame = CGRectMake(d * 0.14f, d * 0.05f, d * 0.72f, d * 0.42f); _badgeGloss.cornerRadius = d * 0.21f;
  _fBadge.layer.cornerRadius = d / 2;
  _fRing.frame = CGRectMake(0, 0, d, d); _fRing.image = [WAUI metalBezelImageSize:d width:MAX(4, floorf(d * 0.075f)) radius:d / 2];
  CGFloat is = floorf(d * 0.42f); _fIcon.frame = CGRectMake(floorf((d - is) / 2), floorf((d - is) / 2), is, is);
  [CATransaction commit];
}

// iPhone (and any narrow portrait screen): icon, texts, spinner, then the "Mentre aspetti" card under the progress, button at the bottom.
// Everything scales with s so the whole stack fits even on a 3.5" screen. Returns the y below the card; with apply:NO it only measures.
- (CGFloat)layoutStacked:(CGFloat)s W:(CGFloat)W y:(CGFloat)y0 apply:(BOOL)apply {
  CGFloat tw = MIN(W - 32, 420), x = (W - tw) / 2;
  UIFont *fb = WAF(14 * s, NO), *fbb = WAF(14 * s, YES);
  CGFloat ih = floorf(84 * s), iw = ih * 2;
  CGFloat h1 = WAH(_body.text, fb, tw), hb = ceilf(17 * s), h3 = MAX(ceilf(16 * s), WAH(_detail.text, fbb, tw));
  CGFloat cw = MIN(W - 24, 440), inW = cw - 36;
  UIFont *fh = WAF(17 * s, YES), *ft = WAF(15 * s, YES), *fcb = WAF(12.5f * s, NO);
  CGFloat th = 0, bh = 0; NSArray *sl = WAFeatureSlides(); NSArray *one;
  for (one in sl) { th = MAX(th, WAH([one objectAtIndex:0], ft, inW)); bh = MAX(bh, WAH([one objectAtIndex:1], fcb, inW)); }   // tallest slide: the card never changes height while it rotates
  CGFloat hh = WAH(_fHead.text, fh, inW), bd = floorf(44 * s);
  CGFloat chh = 8 + hh + 6 + bd + 4 + th + 2 + bh + 4 + 12 + 8;
  CGFloat y = y0 + 6, yIcons = y; y += ih + 12;
  CGFloat yBody = y; y += h1 + 4;
  CGFloat yBold = y; y += hb + 4;
  CGFloat ySpin = y; y += 22;
  CGFloat yDet = y; y += h3 + 8;
  CGFloat yCard = y; y += chh + 10;
  if (apply) {
    _body.font = fb; _bold.font = fbb; _detail.font = fbb; _fHead.font = fh; _fTitle.font = ft; _fBody.font = fcb;
    _icons.frame = CGRectMake(floorf((W - iw) / 2), yIcons, iw, ih);
    _body.frame = CGRectMake(x, yBody, tw, h1); _bold.frame = CGRectMake(x, yBold, tw, hb);
    _spin.center = CGPointMake(W / 2, ySpin + 10); _detail.frame = CGRectMake(x, yDet, tw, h3);
    _fCard.frame = CGRectMake(floorf((W - cw) / 2), yCard, cw, chh);
    CGFloat yy = 8;
    _fHead.frame = CGRectMake(18, yy, inW, hh); yy += hh + 6;
    _fBadge.frame = CGRectMake(floorf((cw - bd) / 2), yy, bd, bd); yy += bd + 4;
    _fTitle.frame = CGRectMake(18, yy, inW, th); yy += th + 2;
    _fBody.frame = CGRectMake(18, yy, inW, bh); yy += bh + 4;
    _fDots.frame = CGRectMake(floorf((cw - 200) / 2), yy, 200, 12);
    [self styleBadge:bd];
  }
  return y;
}

- (void)layoutSubviews {
  [super layoutSubviews];
  CGFloat W = self.bounds.size.width, H = self.bounds.size.height, top = showsTitleBar ? [self statusStrip] + 44 : 0;
  BOOL isPad = (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad);
  _nb.frame = CGRectMake(0, [self statusStrip], W, 44); if (showsTitleBar) [self bringSubviewToFront:_nb];
  BOOL two = (isPad && W >= 700);
  // portrait phone / narrow screen: stacked layout with the card under the progress (shrinks until everything fits)
  if (!two && H >= W && isPad) {                              // the "Mentre aspetti" card exists on the iPad only
    CGFloat sc, btnH = 40; BOOL fit = NO;
    for (sc = 1.0f; sc >= 0.77f; sc -= 0.03f) { if ([self layoutStacked:sc W:W y:top apply:NO] + btnH + 12 <= H) { fit = YES; break; } }
    if (fit) {
      _fCard.hidden = NO;
      [self layoutStacked:sc W:W y:top apply:YES];
      CGFloat sw = MIN(W - 40, 300);
      _setup.hidden = NO; _setup.frame = CGRectMake(floorf((W - sw) / 2), H - btnH - 12, sw, btnH);
      return;
    }
  }
  _body.font = WAF(15, NO); _bold.font = WAF(15, YES); _detail.font = WAF(15, YES);
  _fCard.hidden = !two;
  CGFloat lw = two ? floorf(W * 0.46) : W;                       // width of the column holding the sync animation
  CGFloat iw = MIN(300, lw - 40), ih = iw / 2;
  CGFloat panelH = 44;
  CGFloat tw = MIN(lw - 48, 420), x = (lw - tw) / 2;
  CGFloat h1 = ceilf([_body.text sizeWithFont:_body.font constrainedToSize:CGSizeMake(tw, 400) lineBreakMode:NSLineBreakByWordWrapping].height);
  CGFloat h3 = [_detail.text length] ? ceilf([_detail.text sizeWithFont:_detail.font constrainedToSize:CGSizeMake(tw, 100) lineBreakMode:NSLineBreakByWordWrapping].height) : 0;
  CGFloat y;
  CGFloat need = 8 + ih + 36 + h1 + 12 + 34 + 30 + MAX(h3, 18) + panelH + 8, room = H - top;
  BOOL tight = (need > room);
  if (tight) { iw = MAX(150, iw - 2 * (need - room)); ih = iw / 2; need = 8 + ih + 36 + h1 + 12 + 34 + 30 + MAX(h3, 18) + panelH + 8; }
  _setup.hidden = two ? (need > room + 0.5) : NO;                 // on the iPhone the button is always there: the icons shrink to make room
  if (two) { CGFloat block = ih + 36 + h1 + 12 + 34 + 30 + MAX(h3, 18), avail = H - top - (panelH + 30); y = top + floorf(MAX(12, (avail - block) / 2)); }
  else {
    CGFloat bottom = top + 8 + ih + 36 + h1 + 12 + 34 + 30 + MAX(h3, 18), limit = H - panelH - 24;    // detail text must end above the button
    if (bottom > limit) { iw = MAX(150, iw - 2 * (bottom - limit)); ih = iw / 2; bottom = top + 8 + ih + 36 + h1 + 12 + 34 + 30 + MAX(h3, 18); }
    y = top + 8 + MIN(MAX(0, limit - bottom) * 0.5f, (H - top) * 0.08f);
  }
  _icons.frame = CGRectMake((lw - iw) / 2, y, iw, ih);
  y = CGRectGetMaxY(_icons.frame) + 36;
  _body.frame = CGRectMake(x, y, tw, h1); y += h1 + 12;
  _bold.frame = CGRectMake(x, y, tw, 20); y += 34;
  _spin.center = CGPointMake(lw / 2, y + 10); y += 30;
  _detail.frame = CGRectMake(x, y, tw, h3);
  if (!_setup.hidden) {
    CGFloat sw = MIN(lw - 40, 300), by = H - panelH - 14;
    CGFloat detailBottom = CGRectGetMaxY(_detail.frame) + (h3 < 18 ? 18 - h3 : 0);
    if (detailBottom + 10 > by) _setup.hidden = YES;               // never draw the button over the text
    else _setup.frame = CGRectMake((lw - sw) / 2, by, sw, panelH);
  }
  if (two) {
    _fHead.font = WAF(24, YES); _fTitle.font = WAF(20, YES); _fBody.font = WAF(16, NO);
    CGFloat rw = W - lw - 28, bodyW = rw - 56;
    CGFloat hh = ceilf([_fHead.text sizeWithFont:_fHead.font constrainedToSize:CGSizeMake(bodyW, 200) lineBreakMode:NSLineBreakByWordWrapping].height) + 2;
    CGFloat th = ceilf([_fTitle.text sizeWithFont:_fTitle.font constrainedToSize:CGSizeMake(bodyW, 200) lineBreakMode:NSLineBreakByWordWrapping].height) + 2;
    CGFloat bh = MAX(100, ceilf([_fBody.text sizeWithFont:_fBody.font constrainedToSize:CGSizeMake(bodyW, 400) lineBreakMode:NSLineBreakByWordWrapping].height) + 2);
    CGFloat rh = 22 + hh + 18 + 76 + 14 + th + 8 + bh + 10 + 20 + 22;
    _fCard.frame = CGRectMake(lw, top + floorf(MAX(16, (H - top - rh) / 2)), rw, rh);
    CGFloat yy = 22; _fHead.frame = CGRectMake(28, yy, bodyW, hh); yy += hh + 18;
    _fBadge.frame = CGRectMake((rw - 76) / 2, yy, 76, 76); [self styleBadge:76]; yy += 90;
    _fTitle.frame = CGRectMake(28, yy, bodyW, th); yy += th + 8;
    _fBody.frame = CGRectMake(28, yy, bodyW, bh); yy += bh + 10;
    _fDots.frame = CGRectMake((rw - 200) / 2, yy, 200, 20);
  }
}

- (void)drawRect:(CGRect)r {
  CGContextRef c = UIGraphicsGetCurrentContext();
  CGRect b = self.bounds;
  [WAUI drawLinenInRect:b];                               // the supplied dark linen, tiled, with a soft vignette
  if (showsTitleBar && [self statusStrip] > 0) { [([WAUI flatTheme] ? [WAUI flatBar] : [UIColor blackColor]) setFill]; CGContextFillRect(c, CGRectMake(0, 0, b.size.width, 20)); }   // status bar area, like above the Scan QR bar
}
@end
