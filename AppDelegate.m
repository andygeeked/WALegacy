// Copyright (c) 2026 AndyOldTech (andygeeked). All Rights Reserved.
#import "AppDelegate.h"
#import "MediaViewControllers.h"
#import "WAUI.h"
#import "ListViewControllers.h"
#import "SettingsViewControllers.h"
#import "ChatViewController.h"
#import "ExtraViewControllers.h"
#import "QRPairingViewController.h"
#import "WAReachability.h"
#import "WAPairing.h"
#import "WAKeepAlive.h"
#import <AVFoundation/AVFoundation.h>
#import <QuartzCore/QuartzCore.h>
#include <stdio.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

// Writes the last uncaught exception to Documents/last_crash.txt so a crash can be diagnosed from the device.
static void WAHandleException(NSException *e) {
  NSString *dir = [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) objectAtIndex:0];
  NSMutableString *frames = [NSMutableString string]; int fc = 0;
  for (NSString *ln in [e callStackSymbols]) if ([ln rangeOfString:@"WALegacy"].location != NSNotFound && fc++ < 8) [frames appendFormat:@"%@\n", [ln length] > 70 ? [ln substringFromIndex:[ln length] - 70] : ln];
  NSString *txt = [NSString stringWithFormat:@"%@: %@\n%@\n", [e name], [e reason], frames];
  [txt writeToFile:[dir stringByAppendingPathComponent:@"last_crash.txt"] atomically:YES encoding:NSUTF8StringEncoding error:NULL];
}

#include <execinfo.h>
#include <signal.h>
#include <fcntl.h>
#include <unistd.h>
static char sCrashPath[1024];
static void WAHandleSignal(int sig) {
  int fd = open(sCrashPath, O_WRONLY | O_CREAT | O_APPEND, 0644);
  if (fd >= 0) {
    char hdr[64]; int n = snprintf(hdr, sizeof hdr, "SIGNAL %d\n", sig); write(fd, hdr, n);
    void *bt[40]; int cnt = backtrace(bt, 40); backtrace_symbols_fd(bt, cnt, fd); close(fd);
  }
  signal(sig, SIG_DFL); raise(sig);
}

// ---- iPad side rail -----------------------------------------------------------------------------------------------
// Silver / blue picture cut out of a tab-bar mask, the way iOS 6 paints tab-bar icons: grey gradient, blue gradient with a soft glow when selected.
// Pictures the tab bar does not have: 10 = archive box, 11 = star (black shapes, used as masks like the tab icons).
static UIImage *WARailMask(int icon) {
  if (icon < 10) return [WAUI tabIcon:icon];
  UIGraphicsBeginImageContextWithOptions(CGSizeMake(30, 30), NO, 0);
  [[UIColor blackColor] setFill];
  if (icon == 10) {
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(3, 5, 24, 7) cornerRadius:2] fill];                     // lid
    UIBezierPath *body = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(5, 13.5, 20, 13) cornerRadius:2.5];  // box with a slot cut out
    [body appendPath:[UIBezierPath bezierPathWithRoundedRect:CGRectMake(11, 16.5, 8, 3.2) cornerRadius:1.6]];
    body.usesEvenOddFillRule = YES; [body fill];
  } else {
    UIBezierPath *st = [UIBezierPath bezierPath]; int k;
    for (k = 0; k < 10; k++) {
      CGFloat r = (k % 2 == 0) ? 13.5 : 5.6, a = -M_PI / 2 + k * M_PI / 5;
      CGPoint pt = CGPointMake(15 + r * cos(a), 15.8 + r * sin(a));
      if (k == 0) [st moveToPoint:pt]; else [st addLineToPoint:pt];
    }
    [st closePath]; [st fill];
  }
  UIImage *im = UIGraphicsGetImageFromCurrentImageContext(); UIGraphicsEndImageContext();
  return im;
}
static UIImage *WARailIcon(int icon, BOOL sel) {
  UIImage *mask = [WAUI flatTheme] ? [WAUI flatIconMask:icon filled:sel] : WARailMask(icon); if (!mask || !mask.CGImage) return nil;
  CGSize s = mask.size; const CGFloat pad = 6;
  CGSize cs = CGSizeMake(s.width + 2 * pad, s.height + 2 * pad);
  UIGraphicsBeginImageContextWithOptions(cs, NO, 0);
  CGContextRef c = UIGraphicsGetCurrentContext();
  CGRect r = CGRectMake(pad, pad, s.width, s.height);
  if ([WAUI flatTheme]) {                                         // iOS 7: flat single-colour icon (grey, blue when selected)
    CGContextTranslateCTM(c, 0, cs.height); CGContextScaleCTM(c, 1, -1);
    CGContextClipToMask(c, r, mask.CGImage);
    [(sel ? [WAUI flatBlue] : [WAUI flatSub]) setFill]; CGContextFillRect(c, CGRectMake(0, 0, cs.width, cs.height));
    UIImage *fi = UIGraphicsGetImageFromCurrentImageContext(); UIGraphicsEndImageContext();
    return fi;
  }
  if (sel) {
    CGContextSaveGState(c);
    CGContextSetShadowWithColor(c, CGSizeZero, 5, [[UIColor colorWithRed:0.25 green:0.60 blue:1.0 alpha:0.95] CGColor]);
    [mask drawInRect:r];
    CGContextRestoreGState(c);
  }
  CGContextSaveGState(c);
  CGContextTranslateCTM(c, 0, cs.height); CGContextScaleCTM(c, 1, -1);          // CGContextClipToMask expects a bottom-left origin
  CGContextClipToMask(c, r, mask.CGImage);
  CGFloat un[8] = {0.82, 0.83, 0.86, 1,  0.46, 0.47, 0.52, 1}, se[8] = {0.64, 0.85, 1.0, 1,  0.16, 0.50, 0.92, 1};
  CGColorSpaceRef sp = CGColorSpaceCreateDeviceRGB();
  CGGradientRef g = CGGradientCreateWithColorComponents(sp, sel ? se : un, NULL, 2);
  CGContextDrawLinearGradient(c, g, CGPointMake(0, cs.height - pad), CGPointMake(0, pad), 0);   // flipped space: cs.height - pad is the top of the icon
  CGGradientRelease(g); CGColorSpaceRelease(sp);
  CGContextRestoreGState(c);
  UIImage *im = UIGraphicsGetImageFromCurrentImageContext(); UIGraphicsEndImageContext();
  return im;
}
// Dark rounded backing behind the selected item, like the selected tab of the iOS 6 tab bar.
static UIImage *WARailBacking(void) {
  static UIImage *im = nil; if (im) return im;
  UIGraphicsBeginImageContextWithOptions(CGSizeMake(20, 20), NO, 0);
  CGContextRef c = UIGraphicsGetCurrentContext();
  UIBezierPath *rr = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(0.5, 0.5, 19, 19) cornerRadius:6];
  [[UIColor colorWithWhite:0 alpha:0.42] setFill]; [rr fill];
  CGContextSaveGState(c); [rr addClip];
  CGColorSpaceRef sp = CGColorSpaceCreateDeviceRGB();
  CGFloat cols[8] = {0, 0, 0, 0.45,  0, 0, 0, 0};
  CGGradientRef g = CGGradientCreateWithColorComponents(sp, cols, NULL, 2);
  CGContextDrawLinearGradient(c, g, CGPointMake(0, 0), CGPointMake(0, 8), 0);       // inner shadow along the top edge
  CGGradientRelease(g); CGColorSpaceRelease(sp);
  CGContextRestoreGState(c);
  [[UIColor colorWithWhite:1 alpha:0.10] setStroke]; rr.lineWidth = 1; [rr stroke];
  im = [UIGraphicsGetImageFromCurrentImageContext() resizableImageWithCapInsets:UIEdgeInsetsMake(9, 9, 9, 9)];
  UIGraphicsEndImageContext();
  return im;
}

#define kRailN 7                                                 // items: Chats, Status, Calls, Archived, Starred | Settings, Profile
#define kRailTop 5                                               // the first five sit at the top, the rest at the bottom
static const int kRailTab[kRailN]  = {0, 1, 4, 10, 11, 2, 3};    // what each item selects: a tab-bar index, or 10 = archived chats, 11 = starred messages
static const int kRailIcon[kRailN] = {0, 5, 4, 10, 11, 2, 3};    // picture of each item (see WARailMask)
static NSString *RailTitle(int i) {
  switch (i) { case 0: return WAT(@"Chats"); case 1: return WAT(@"Status"); case 2: return WAT(@"Calls"); case 3: return WAT(@"Archived"); case 4: return WAT(@"Con stella");
    case 5: return WAT(@"Settings"); default: return WAT(@"Profile"); }
}
static const CGFloat kRailW = 62, kListW = 300, kInfoW = 340;

@implementation WASideRail {
  UIImageView *_back;
  NSMutableArray *_btns;
  UILabel *_badge;
}
- (id)initWithFrame:(CGRect)f {
  self = [super initWithFrame:f];
  if (!self) return nil;
  self.backgroundColor = [WAUI flatTheme] ? [WAUI flatBar] : [UIColor blackColor]; self.contentMode = UIViewContentModeRedraw;
  _back = [[UIImageView alloc] initWithImage:WARailBacking()]; [self addSubview:_back]; _back.hidden = [WAUI flatTheme];
  _btns = [NSMutableArray array];
  int i;
  for (i = 0; i < kRailN; i++) {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom]; b.tag = 100 + i;                // not 0...4: viewWithTag: also matches the button itself, and the picture and label use tags 1 and 2
    UIImageView *iv = [[UIImageView alloc] init]; iv.tag = 1; iv.userInteractionEnabled = NO; iv.contentMode = UIViewContentModeCenter; [b addSubview:iv];
    UILabel *l = [[UILabel alloc] init]; l.tag = 2; l.userInteractionEnabled = NO; l.backgroundColor = [UIColor clearColor];
    l.font = [UIFont boldSystemFontOfSize:10]; l.textAlignment = NSTextAlignmentCenter; l.adjustsFontSizeToFitWidth = YES; l.minimumScaleFactor = 0.7;
    if ([WAUI flatTheme]) { l.font = [UIFont systemFontOfSize:10]; } else { l.shadowColor = [UIColor colorWithWhite:0 alpha:0.8]; l.shadowOffset = CGSizeMake(0, -1); }
    l.text = RailTitle(i); [b addSubview:l];
    [b addTarget:self action:@selector(tapped:) forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:b]; [_btns addObject:b];
  }
  _badge = [[UILabel alloc] init]; _badge.hidden = YES; _badge.userInteractionEnabled = NO;
  _badge.font = [UIFont boldSystemFontOfSize:11]; _badge.textColor = [UIColor whiteColor]; _badge.textAlignment = NSTextAlignmentCenter;
  _badge.backgroundColor = [WAUI flatTheme] ? WA_RGB(255, 59, 48) : WA_RGB(212, 38, 38); _badge.layer.cornerRadius = 9; _badge.layer.borderWidth = [WAUI flatTheme] ? 0 : 1.5; _badge.layer.borderColor = [[UIColor whiteColor] CGColor];
  if (![WAUI flatTheme]) { _badge.layer.shadowColor = [[UIColor blackColor] CGColor]; _badge.layer.shadowOpacity = 0.6; _badge.layer.shadowRadius = 2; _badge.layer.shadowOffset = CGSizeMake(0, 1); }
  [self addSubview:_badge];
  [self refreshItems];
  return self;
}
- (void)drawRect:(CGRect)rect {
  CGContextRef c = UIGraphicsGetCurrentContext(); CGRect b = self.bounds;
  if ([WAUI flatTheme]) { [[WAUI flatBar] setFill]; CGContextFillRect(c, b); [[WAUI flatLine] setFill]; CGContextFillRect(c, CGRectMake(b.size.width - 0.5f, 0, 0.5f, b.size.height)); return; }
  [WAUI drawLinenInRect:b];                                                            // dark linen, same as the sync screen
  CGColorSpaceRef sp = CGColorSpaceCreateDeviceRGB();
  CGFloat cols[8] = {1, 1, 1, 0.07,  0, 0, 0, 0.32};
  CGGradientRef g = CGGradientCreateWithColorComponents(sp, cols, NULL, 2);
  CGContextDrawLinearGradient(c, g, CGPointMake(0, 0), CGPointMake(b.size.width, 0), 0);   // lighter at the left, darker towards the list
  CGGradientRelease(g); CGColorSpaceRelease(sp);
  [[UIColor colorWithWhite:0 alpha:0.85] setFill]; CGContextFillRect(c, CGRectMake(b.size.width - 1, 0, 1, b.size.height));
  [[UIColor colorWithWhite:1 alpha:0.10] setFill]; CGContextFillRect(c, CGRectMake(b.size.width - 2, 0, 1, b.size.height));
}
- (void)layoutSubviews {
  [super layoutSubviews];
  CGFloat W = self.bounds.size.width, H = self.bounds.size.height, ih = 58, top = 12, bot = 12;
  int i;
  for (i = 0; i < kRailN; i++) {
    UIButton *b = [_btns objectAtIndex:i];
    CGFloat y = (i < kRailTop) ? top + i * ih : H - bot - (kRailN - i) * ih;          // Chats ... Starred from the top; Settings, Profile at the bottom
    b.frame = CGRectMake(0, y, W - 2, ih);
    [b viewWithTag:1].frame = CGRectMake(0, 3, W - 2, 30);
    [b viewWithTag:2].frame = CGRectMake(2, 37, W - 6, 13);
  }
  [self placeBacking:NO];
  [self placeBadge];
}
- (void)placeBacking:(BOOL)anim {
  int idx = 0, i; for (i = 0; i < kRailN; i++) if (kRailTab[i] == _selected) idx = i;
  UIView *b = [_btns objectAtIndex:idx];
  CGRect f = CGRectInset(b.frame, 3, 1);
  if (anim) [UIView animateWithDuration:0.16 animations:^{ _back.frame = f; }]; else _back.frame = f;
}
- (void)placeBadge {
  UIView *b = [_btns objectAtIndex:0];
  CGFloat w = MAX(18, [_badge.text sizeWithFont:_badge.font].width + 10);
  _badge.frame = CGRectMake(b.frame.origin.x + b.frame.size.width / 2 + 2, b.frame.origin.y - 1, w, 18);
}
- (void)refreshItems {
  int i;
  for (i = 0; i < kRailN; i++) {
    UIButton *b = [_btns objectAtIndex:i]; BOOL sel = (kRailTab[i] == _selected);
    ((UIImageView *)[b viewWithTag:1]).image = WARailIcon(kRailIcon[i], sel);
    UILabel *l = (UILabel *)[b viewWithTag:2];
    l.textColor = [WAUI flatTheme] ? (sel ? [WAUI flatBlue] : [WAUI flatSub]) : (sel ? [UIColor whiteColor] : [UIColor colorWithRed:0.66 green:0.68 blue:0.73 alpha:1]);
  }
}
- (void)setSelected:(NSInteger)s { if (s == _selected && _back.frame.size.width > 0) return; _selected = s; [self refreshItems]; [self placeBacking:(self.window != nil)]; }
- (void)tapped:(UIButton *)b {
  NSInteger t = kRailTab[b.tag - 100];
  [self setSelected:t];
  if (self.onSelect) self.onSelect(t);
}
- (void)setUnread:(NSInteger)n {
  if (n <= 0) { _badge.hidden = YES; return; }
  _badge.text = n > 99 ? @"99+" : [NSString stringWithFormat:@"%ld", (long)n]; _badge.hidden = NO; [self placeBadge];
}
@end

// iPad container (replaces UISplitViewController): icon rail and chat list on the left, chat in the middle, optional contact-info column on the right.
// The list can slide away to show the chat full screen.
@implementation WASplitContainer
- (id)initWithMaster:(UIViewController *)m detail:(UIViewController *)d { self = [super init]; if (self) { _master = m; _detail = d; } return self; }
- (void)viewDidLoad {
  [super viewDidLoad];
  self.view.backgroundColor = [WAUI flatTheme] ? [WAUI flatBackground] : [UIColor blackColor]; self.view.clipsToBounds = YES;
  [self addChildViewController:_master]; [self.view addSubview:_master.view]; [_master didMoveToParentViewController:self];
  [self addChildViewController:_detail]; [self.view addSubview:_detail.view]; [_detail didMoveToParentViewController:self];
  _master.view.autoresizingMask = UIViewAutoresizingNone; _detail.view.autoresizingMask = UIViewAutoresizingNone;
  if (_rail) { _rail.autoresizingMask = UIViewAutoresizingNone; [self.view addSubview:_rail]; }
  [self layoutPanes];
}
- (void)layoutPanes {
  CGRect b = self.view.bounds; CGFloat h = b.size.height;
  CGFloat rw = _rail ? kRailW : 0, mw = _rail ? kListW : 320, left = rw + mw;
  CGFloat tbh = 0;                                  // with the rail the tab bar is pushed just below the screen edge (it is clipped), so the lists use the full height
  if (_rail && [_master isKindOfClass:[UITabBarController class]]) { tbh = ((UITabBarController *)_master).tabBar.frame.size.height; if (tbh < 20) tbh = 49; }
  BOOL land = b.size.width > b.size.height;
  CGFloat dx = _full ? 0 : left + 1;
  CGFloat dw = b.size.width - dx - ((_info && land) ? kInfoW : 0);     // landscape: the chat gets narrower; portrait: the info column slides over it
  if (_full) { _rail.frame = CGRectMake(-left, 0, rw, h); _master.view.frame = CGRectMake(rw - left, 0, mw, h + tbh); }
  else { _rail.frame = CGRectMake(0, 0, rw, h); _master.view.frame = CGRectMake(rw, 0, mw, h + tbh); }
  _detail.view.frame = CGRectMake(dx, 0, dw, h);
  if (_info) {
    _info.view.frame = CGRectMake(b.size.width - kInfoW, 0, kInfoW, h);
    CALayer *l = _info.view.layer; l.shadowColor = [[UIColor blackColor] CGColor]; l.shadowRadius = 8; l.shadowOffset = CGSizeMake(-3, 0);
    l.shadowOpacity = land ? 0 : 0.55; l.shadowPath = [[UIBezierPath bezierPathWithRect:_info.view.bounds] CGPath];
  }
}
- (void)viewWillLayoutSubviews { [super viewWillLayoutSubviews]; [self layoutPanes]; }
- (void)setFull:(BOOL)f animated:(BOOL)anim {
  _full = f;
  if (!anim) { [self layoutPanes]; return; }
  [UIView animateWithDuration:0.35 delay:0 options:UIViewAnimationOptionCurveEaseInOut | UIViewAnimationOptionBeginFromCurrentState animations:^{ [self layoutPanes]; } completion:nil];
}
- (void)showInfo:(UIViewController *)c animated:(BOOL)anim {
  if (!c) return;
  BOOL replacing = (_info != nil);
  if (replacing) { UIViewController *o = _info; _info = nil; [o willMoveToParentViewController:nil]; [o.view removeFromSuperview]; [o removeFromParentViewController]; }
  _info = c;
  [self addChildViewController:c]; [self.view addSubview:c.view]; [c didMoveToParentViewController:self];
  c.view.autoresizingMask = UIViewAutoresizingNone;
  CGRect b = self.view.bounds;
  if (anim && !replacing) {
    c.view.frame = CGRectMake(b.size.width, 0, kInfoW, b.size.height);                // starts off the right edge, then slides in while the chat narrows
    [UIView animateWithDuration:0.28 delay:0 options:UIViewAnimationOptionCurveEaseInOut animations:^{ [self layoutPanes]; } completion:nil];
  } else [self layoutPanes];
}
- (void)hideInfoAnimated:(BOOL)anim {
  UIViewController *c = _info; if (!c) return;
  _info = nil;                                                                        // layoutPanes now gives the chat its full width back
  void (^fin)(BOOL) = ^(BOOL done) { [c willMoveToParentViewController:nil]; [c.view removeFromSuperview]; [c removeFromParentViewController]; };
  if (!anim) { fin(YES); [self layoutPanes]; return; }
  CGRect b = self.view.bounds;
  [UIView animateWithDuration:0.25 delay:0 options:UIViewAnimationOptionCurveEaseInOut animations:^{
    [self layoutPanes]; c.view.frame = CGRectMake(b.size.width, 0, kInfoW, b.size.height);
  } completion:fin];
}
- (BOOL)shouldAutorotate { return YES; }
- (NSUInteger)supportedInterfaceOrientations { return UIInterfaceOrientationMaskAll; }
- (BOOL)shouldAutorotateToInterfaceOrientation:(UIInterfaceOrientation)o { return YES; }
@end

// ---- update check ----------------------------------------------------------------------------------------------
// Keep kWAAppBuild equal to the "build #NN" marker in WAPairing.m. docs/version.json on the project site announces the newest build.
static const int kWAAppBuild = 174;
static NSString *const kWAUpdateJSON = @"https://andygeeked.github.io/WALegacy/version.json";
static NSString *sWAUpdateURL;
void WACheckForUpdate(BOOL force) {
  NSUserDefaults *u = [NSUserDefaults standardUserDefaults]; NSTimeInterval now = [[NSDate date] timeIntervalSince1970];
  if (!force && now - [u doubleForKey:@"wa_updchk"] < 1800) return;                    // at most every 30 minutes; a failed check does not count
  dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
    NSArray *urls = [NSArray arrayWithObjects:kWAUpdateJSON, @"https://raw.githubusercontent.com/andygeeked/WALegacy/main/docs/version.json", @"http://andygeeked.github.io/WALegacy/version.json", nil];
    id j = nil; NSUInteger ui;
    for (ui = 0; ui < [urls count] && ![j isKindOfClass:[NSDictionary class]]; ui++) {                 // several addresses: an old iPhone may not trust one of the certificates
      NSString *us = [NSString stringWithFormat:@"%@?t=%d", [urls objectAtIndex:ui], (int)now];
      NSMutableURLRequest *rq = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:us] cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:12];
      NSData *d = [NSURLConnection sendSynchronousRequest:rq returningResponse:nil error:nil];
      if ([d length]) j = [NSJSONSerialization JSONObjectWithData:d options:0 error:nil];
    }
    if (![j isKindOfClass:[NSDictionary class]]) return;
    [u setDouble:now forKey:@"wa_updchk"]; [u synchronize];
    int rev = [[j objectForKey:@"waRev"] intValue]; if (rev > 0) WASetRevision(rev);
    int b = [[j objectForKey:@"build"] intValue];
    NSString *ver = [[j objectForKey:@"version"] description], *url = [[j objectForKey:@"url"] description];
    if (![url hasPrefix:@"http"]) url = nil;
    if (b > kWAAppBuild && (force || now - [u doubleForKey:@"wa_updshown"] > 6 * 3600 || [u integerForKey:@"wa_updseen"] != b)) {   // shown again every 6 hours until updated
      [u setInteger:b forKey:@"wa_updseen"]; [u setDouble:now forKey:@"wa_updshown"]; [u synchronize];
      dispatch_async(dispatch_get_main_queue(), ^{
        sWAUpdateURL = url;
        NSString *msg = [NSString stringWithFormat:WAT(@"\u00c8 disponibile una nuova versione di WALegacy (%@, build %d). Aggiornala per continuare a usare WhatsApp senza problemi."), [ver length] ? ver : @"", b];
        UIAlertView *av = [[UIAlertView alloc] initWithTitle:WAT(@"Aggiornamento disponibile") message:msg delegate:(id)[UIApplication sharedApplication].delegate cancelButtonTitle:WAT(@"Pi\u00f9 tardi") otherButtonTitles:([url length] ? WAT(@"Aggiorna") : nil), nil];
        av.tag = 9302; [av show];
      });
    }
  });
}

// ---- iPad: panes for the rail sections ----------------------------------------------------------------------------------
// The big area on the right of the lists. A chat fills it; for every other rail item (Status, Calls, Archived, Starred, Settings, Profile) it shows
// a cream card on the dark linen, like the sync screen, instead of an empty wallpaper.
typedef enum { WAPaneChats = 0, WAPaneStatus, WAPaneCalls, WAPaneArchived, WAPaneStarred, WAPaneSettings, WAPaneProfile } WAPaneKind;
#define kPaneBadge 96.0f
#define kPaneBtn 64.0f

static WAPaneKind WAPaneKindForRail(NSInteger t) {                    // t = what the rail item selects: a tab index, 10 = archived chats, 11 = starred messages
  switch (t) {
    case 1: return WAPaneStatus;
    case 4: return WAPaneCalls;
    case 10: return WAPaneArchived;
    case 11: return WAPaneStarred;
    case 2: return WAPaneSettings;
    case 3: return WAPaneProfile;
    default: return WAPaneChats;
  }
}
static CGFloat WAPaneTextH(NSString *t, UIFont *f, CGFloat w) {
  if (![t length]) return 0;
  return ceilf([t sizeWithFont:f constrainedToSize:CGSizeMake(w, 800) lineBreakMode:NSLineBreakByWordWrapping].height);
}
static UILabel *WAPaneLabel(CGFloat sz, BOOL bold, UIColor *col) {
  UILabel *l = [[UILabel alloc] init];
  l.backgroundColor = [UIColor clearColor]; l.textColor = col; l.shadowColor = [UIColor clearColor];
  l.font = bold ? [UIFont boldSystemFontOfSize:sz] : [UIFont systemFontOfSize:sz];
  l.textAlignment = NSTextAlignmentCenter; l.numberOfLines = 0; l.lineBreakMode = NSLineBreakByWordWrapping;
  return l;
}
// A white picture with a dark-green copy one point lower (letterpress) for the round green badge; the shape is a tab-bar picture drawn as a vector mask.
static UIImage *WAPaneGlyphTint(int glyph, CGFloat pt, UIColor *shadow) {
  UIImage *mask = (glyph == 4) ? [WAUI tabIcon:4] : [WAUI glyphMask:glyph size:pt];       // the calls picture is the supplied handset artwork
  if (!mask || !mask.CGImage) return nil;
  const CGFloat pad = 3;
  CGSize cs = CGSizeMake(pt + 2 * pad, pt + 2 * pad);
  UIGraphicsBeginImageContextWithOptions(cs, NO, 0);
  CGContextRef c = UIGraphicsGetCurrentContext();
  CGContextTranslateCTM(c, 0, cs.height); CGContextScaleCTM(c, 1, -1);          // CGContextClipToMask expects a bottom-left origin
  CGRect all = CGRectMake(0, 0, cs.width, cs.height);
  CGContextSaveGState(c);
  CGContextClipToMask(c, CGRectMake(pad, pad - 1.5f, pt, pt), mask.CGImage);     // flipped space: a smaller y is lower on the screen
  [shadow setFill]; CGContextFillRect(c, all);
  CGContextRestoreGState(c);
  CGContextSaveGState(c);
  CGContextClipToMask(c, CGRectMake(pad, pad, pt, pt), mask.CGImage);
  [[UIColor whiteColor] setFill]; CGContextFillRect(c, all);
  CGContextRestoreGState(c);
  UIImage *im = UIGraphicsGetImageFromCurrentImageContext(); UIGraphicsEndImageContext();
  return im;
}
static UIImage *WAPaneGlyph(int glyph, CGFloat pt) { return WAPaneGlyphTint(glyph, pt, [UIColor colorWithRed:0.03 green:0.27 blue:0.07 alpha:0.9]); }

@interface WAPaneView : UIView
- (id)initWithGlyph:(int)glyph head:(NSString *)head body:(NSString *)body actions:(NSArray *)actions;   // actions: { glyph number, title } round buttons under the text
@end
@implementation WAPaneView {
  UIImageView *_card, *_ring, *_icon;
  UIView *_badge;
  CAGradientLayer *_grad, *_gloss;
  UILabel *_head, *_body;
  NSMutableArray *_btns, *_btnLabels;
}
- (id)initWithGlyph:(int)glyph head:(NSString *)head body:(NSString *)body actions:(NSArray *)actions {
  self = [super initWithFrame:CGRectMake(0, 0, 640, 700)];
  if (!self) return nil;
  BOOL flat = [WAUI flatTheme];
  self.backgroundColor = flat ? [WAUI flatBackground] : [UIColor colorWithWhite:0.16f alpha:1]; self.opaque = YES; self.contentMode = UIViewContentModeRedraw;
  self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
  const CGFloat d = kPaneBadge;
  _card = [[UIImageView alloc] initWithImage:[WAUI panelImage]]; _card.userInteractionEnabled = YES; [self addSubview:_card]; [WAUI cardShadow:_card];
  _badge = [[UIView alloc] initWithFrame:CGRectMake(0, 0, d, d)];
  _badge.backgroundColor = [UIColor clearColor]; _badge.layer.cornerRadius = d / 2;
  if (!flat) { _badge.layer.shadowColor = [UIColor blackColor].CGColor; _badge.layer.shadowOpacity = 0.35f; _badge.layer.shadowOffset = CGSizeMake(0, 2); _badge.layer.shadowRadius = 3; }
  [_card addSubview:_badge];
  _grad = [CAGradientLayer layer];
  _grad.colors = [NSArray arrayWithObjects:(id)[UIColor colorWithRed:0.48 green:0.84 blue:0.42 alpha:1].CGColor, (id)[UIColor colorWithRed:0.12 green:0.55 blue:0.19 alpha:1].CGColor, nil];
  if (flat) _grad.colors = [NSArray arrayWithObjects:(id)WA_RGB(52, 199, 89).CGColor, (id)WA_RGB(52, 199, 89).CGColor, nil];     // iOS 7 green, flat
  _grad.frame = CGRectMake(0, 0, d, d); _grad.cornerRadius = d / 2;
  [_badge.layer addSublayer:_grad];
  _gloss = [CAGradientLayer layer];
  _gloss.colors = [NSArray arrayWithObjects:(id)[UIColor colorWithWhite:1 alpha:0.55].CGColor, (id)[UIColor colorWithWhite:1 alpha:0.05].CGColor, nil];
  _gloss.frame = CGRectMake(d * 0.14f, d * 0.05f, d * 0.72f, d * 0.42f); _gloss.cornerRadius = d * 0.21f;
  if (!flat) [_badge.layer addSublayer:_gloss];
  UIImage *g = flat ? WAPaneGlyphTint(glyph, 46, [UIColor whiteColor]) : WAPaneGlyph(glyph, 46);
  _icon = [[UIImageView alloc] initWithImage:g];
  _icon.frame = CGRectMake(floorf((d - g.size.width) / 2), floorf((d - g.size.height) / 2), g.size.width, g.size.height);
  [_badge addSubview:_icon];
  _ring = [[UIImageView alloc] initWithFrame:CGRectMake(0, 0, d, d)]; _ring.userInteractionEnabled = NO;     // metallic bezel around the picture
  _ring.image = [WAUI metalBezelImageSize:d width:MAX(4, floorf(d * 0.075f)) radius:d / 2];
  [_badge addSubview:_ring];
  _head = WAPaneLabel(24, YES, flat ? [WAUI flatText] : [UIColor colorWithRed:0.16 green:0.18 blue:0.23 alpha:1]); _head.text = head; [_card addSubview:_head];
  _body = WAPaneLabel(16, NO, flat ? [WAUI flatSub] : [UIColor colorWithRed:0.27 green:0.31 blue:0.36 alpha:1]); _body.text = body; [_card addSubview:_body];
  _btns = [NSMutableArray array]; _btnLabels = [NSMutableArray array];
  NSUInteger ai;
  for (ai = 0; ai < [actions count]; ai++) {                                       // round grey buttons with a metallic ring, like the sync screen badge
    NSArray *a = [actions objectAtIndex:ai];
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom]; b.tag = (NSInteger)ai; b.frame = CGRectMake(0, 0, kPaneBtn, kPaneBtn);
    b.showsTouchWhenHighlighted = YES;
    CAGradientLayer *bg = [CAGradientLayer layer]; bg.frame = CGRectMake(0, 0, kPaneBtn, kPaneBtn); bg.cornerRadius = kPaneBtn / 2;
    bg.colors = [NSArray arrayWithObjects:(id)[UIColor colorWithWhite:0.52 alpha:1].CGColor, (id)[UIColor colorWithWhite:0.20 alpha:1].CGColor, nil];
    if (flat) { UIColor *fb = [WAUI darkTheme] ? WA_RGB(58, 58, 62) : WA_RGB(229, 229, 234); bg.colors = [NSArray arrayWithObjects:(id)fb.CGColor, (id)fb.CGColor, nil]; }
    [b.layer addSublayer:bg];
    UIImage *gi = WAPaneGlyphTint([[a objectAtIndex:0] intValue], 28, flat ? [WAUI flatBlue] : [UIColor colorWithWhite:0 alpha:0.7]);
    UIImageView *iv = [[UIImageView alloc] initWithImage:gi]; iv.userInteractionEnabled = NO;
    iv.frame = CGRectMake(floorf((kPaneBtn - gi.size.width) / 2), floorf((kPaneBtn - gi.size.height) / 2), gi.size.width, gi.size.height); [b addSubview:iv];
    UIImageView *rg = [[UIImageView alloc] initWithFrame:CGRectMake(0, 0, kPaneBtn, kPaneBtn)]; rg.userInteractionEnabled = NO;
    rg.image = [WAUI metalBezelImageSize:kPaneBtn width:3 radius:kPaneBtn / 2]; if (!flat) [b addSubview:rg];
    [b addTarget:self action:@selector(actionTapped:) forControlEvents:UIControlEventTouchUpInside];
    [_card addSubview:b]; [_btns addObject:b];
    UILabel *bl = WAPaneLabel(13, YES, flat ? [WAUI flatText] : [UIColor colorWithRed:0.16 green:0.18 blue:0.23 alpha:1]); bl.text = [a objectAtIndex:1]; [_card addSubview:bl]; [_btnLabels addObject:bl];
  }
  return self;
}
- (void)actionTapped:(UIButton *)b {                                                // the Status list on the left does the work (photo sheet / text editor)
  [[NSNotificationCenter defaultCenter] postNotificationName:@"WAStatusAdd" object:(b.tag == 0 ? @"text" : @"photo")];
}
- (void)drawRect:(CGRect)r { [WAUI drawLinenInRect:self.bounds]; }
- (void)layoutSubviews {
  [super layoutSubviews];
  CGFloat W = self.bounds.size.width, H = self.bounds.size.height, d = kPaneBadge;
  CGFloat cw = MIN(W - 64, 460), inW = cw - 56;
  CGFloat hh = WAPaneTextH(_head.text, _head.font, inW), bh = WAPaneTextH(_body.text, _body.font, inW);
  CGFloat ch = 30 + d + 18 + hh + 10 + bh + 30 + ([_btns count] ? 22 + kPaneBtn + 6 + 18 : 0);
  CGFloat y0 = MAX(20, floorf((H - ch) / 2) - 24);                                // a little above the middle, like the card of the sync screen
  _card.frame = CGRectMake(floorf((W - cw) / 2), y0, cw, ch);
  CGFloat yy = 30;
  _badge.frame = CGRectMake(floorf((cw - d) / 2), yy, d, d); yy += d + 18;
  _head.frame = CGRectMake(28, yy, inW, hh); yy += hh + 10;
  _body.frame = CGRectMake(28, yy, inW, bh); yy += bh + 22;
  NSUInteger n = [_btns count], bi; CGFloat gap = 40, x0 = floorf((cw - (n * kPaneBtn + (n ? n - 1 : 0) * gap)) / 2);
  for (bi = 0; bi < n; bi++) {
    CGFloat bx = x0 + bi * (kPaneBtn + gap);
    ((UIView *)[_btns objectAtIndex:bi]).frame = CGRectMake(bx, yy, kPaneBtn, kPaneBtn);
    ((UIView *)[_btnLabels objectAtIndex:bi]).frame = CGRectMake(bx - 20, yy + kPaneBtn + 6, kPaneBtn + 40, 18);
  }
}
@end

@interface WAPaneViewController : UIViewController
- (id)initWithKind:(WAPaneKind)kind;
- (WAPaneKind)kind;
@end
@implementation WAPaneViewController {
  WAPaneKind _kind;
}
- (id)initWithKind:(WAPaneKind)kind {
  self = [super init];
  if (self) _kind = kind;
  return self;
}
- (WAPaneKind)kind { return _kind; }
- (void)loadView {
  int glyph = 0; NSString *title = nil, *head = nil, *body = nil; NSArray *acts = nil;
  switch (_kind) {
    case WAPaneStatus:
      glyph = 5; title = WAT(@"Status"); head = WAT(@"Condividi stati");
      body = WAT(@"Condividi foto e testi che spariscono dopo 24 ore.");
      acts = [NSArray arrayWithObjects:[NSArray arrayWithObjects:[NSNumber numberWithInt:12], WAT(@"Stato di testo"), nil], [NSArray arrayWithObjects:[NSNumber numberWithInt:13], WAT(@"Foto"), nil], nil];
      break;
    case WAPaneCalls:
      glyph = 4; title = WAT(@"Calls"); head = title;
      body = WAT(@"Le chiamate WhatsApp non sono ancora supportate. Dalla scheda di un contatto puoi fare una normale chiamata o una videochiamata FaceTime.");
      break;
    case WAPaneArchived:
      glyph = 10; title = WAT(@"Archived"); head = title;
      body = WAT(@"Le chat archiviate non compaiono nella lista principale. Toccane una per aprirla.");
      break;
    case WAPaneStarred:
      glyph = 11; title = WAT(@"Messaggi con stella"); head = WAT(@"Con stella");
      body = WAT(@"Tocca un messaggio con la stella nella lista per aprire la sua chat. Per aggiungerne uno, tieni premuto un messaggio e scegli Stella.");
      break;
    case WAPaneSettings: {
      glyph = 2; title = WAT(@"Settings"); head = title;
      NSString *ver = [[[NSBundle mainBundle] infoDictionary] objectForKey:@"CFBundleShortVersionString"];
      body = [NSString stringWithFormat:@"%@\n\nWALegacy %@ (build %d)", WAT(@"Scegli una voce dalla lista a sinistra."), [ver length] ? ver : @"", kWAAppBuild];
      break;
    }
    case WAPaneProfile:
      glyph = 3; title = WAT(@"Profile"); head = title;
      body = WAT(@"Qui trovi il tuo nome, la tua foto e le info del tuo account.");
      break;
    default:
      glyph = 0; title = WAT(@"Chats"); head = WAT(@"Seleziona una chat");
      body = WAT(@"Tocca una chat nella lista a sinistra per leggere e rispondere.");
      break;
  }
  self.title = title;
  self.navigationItem.titleView = [WAUI titleViewWithText:title];
  self.view = [[WAPaneView alloc] initWithGlyph:glyph head:head body:body actions:acts];
}
- (void)viewWillAppear:(BOOL)animated {
  [super viewWillAppear:animated];
  if (![WAUI flatTheme]) self.navigationController.navigationBar.tintColor = [WAUI navTint];
}
@end

static BOOL sThemePending = NO;                                  // true while the first-launch theme question is shown
@implementation AppDelegate {
  UIBackgroundTaskIdentifier _kaTask;
  void (^_kaHandler)(void);
  WANetKind _lastNet;
  UIAlertView *_netAlert;
}

// Wi-Fi lost / restored / switched to cellular: tell the user (dismissing any older network alert first).
- (void)netChanged:(NSNotification *)n {
  WANetKind now = [WAReachability shared].kind, was = _lastNet;
  if (now == was) return;
  _lastNet = now;
  NSString *title = nil, *msg = nil;
  if (now == WANetNone) {
    title = WAT(@"Sei offline");
    msg = (was == WANetWiFi) ? WAT(@"Connessione Wi-Fi persa. I messaggi verranno inviati appena torni online.") : WAT(@"Connessione persa. I messaggi verranno inviati appena torni online.");
  } else if (was == WANetNone) {
    title = WAT(@"Sei di nuovo online");
    msg = (now == WANetWiFi) ? WAT(@"Connessione Wi-Fi ripristinata.") : WAT(@"Connessione ripristinata tramite dati cellulare.");
  } else {
    title = WAT(@"Rete cambiata");
    msg = (now == WANetWiFi) ? WAT(@"Ora usi il Wi-Fi.") : WAT(@"Wi-Fi non disponibile: ora usi i dati cellulare.");
  }
  if (_netAlert) { [_netAlert dismissWithClickedButtonIndex:0 animated:NO]; _netAlert = nil; }
  if (now != WANetNone) [[WAPairing live] resyncNow];          // network is back (or changed): drop the dead connection and log in again at once, the server then delivers what we missed
  _netAlert = [[UIAlertView alloc] initWithTitle:title message:msg delegate:nil cancelButtonTitle:@"OK" otherButtonTitles:nil];
  [_netAlert show];
}

// Freeze detector: a background timer asks the main thread to answer; when it takes too long the delay and the situation are written to the log
// (Settings > Connection log), so a random stutter can be tied to what the app was doing.
static void WAStartStallWatch(void) {
  static dispatch_source_t tm = NULL; if (tm) return;
  tm = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_LOW, 0));
  dispatch_source_set_timer(tm, dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC), 1 * NSEC_PER_SEC, 100 * NSEC_PER_MSEC);
  static volatile BOOL waiting = NO;
  dispatch_source_set_event_handler(tm, ^{
    if (waiting) return; waiting = YES;
    CFAbsoluteTime t0 = CFAbsoluteTimeGetCurrent();
    dispatch_async(dispatch_get_main_queue(), ^{
      waiting = NO; int ms = (int)((CFAbsoluteTimeGetCurrent() - t0) * 1000);
      if (ms < 700 || [UIApplication sharedApplication].applicationState != UIApplicationStateActive) return;
      WAStore *st = [WAStore shared];
      [WAPairing appendLog:[NSString stringWithFormat:@"app ferma per %d ms (sync=%d, chat aperta=%d, chat=%lu)", ms, st.syncing ? 1 : 0, [st.openChatId length] ? 1 : 0, (unsigned long)[st.chats count]]];
    });
  });
  dispatch_resume(tm);
}
static void WALogChatKit(void) {            // once: list the bubble pictures of the system Messages framework in the log
  if ([[NSUserDefaults standardUserDefaults] boolForKey:@"wa_ckdump"]) return;
  [[NSUserDefaults standardUserDefaults] setBool:YES forKey:@"wa_ckdump"];
  dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_LOW, 0), ^{
    NSFileManager *fm = [NSFileManager defaultManager]; NSString *root = @"/System/Library/PrivateFrameworks/ChatKit.framework";
    if (![fm fileExistsAtPath:root]) { [WAPairing appendLog:@"chatkit: cartella non trovata"]; return; }
    NSDirectoryEnumerator *en = [fm enumeratorAtPath:root]; NSString *f; int n = 0;
    while ((f = [en nextObject]) && n < 80) {
      NSString *l = [f lowercaseString];
      if ([l hasSuffix:@".png"] && ([l rangeOfString:@"balloon"].location != NSNotFound || [l rangeOfString:@"bubble"].location != NSNotFound)) { [WAPairing appendLog:[@"chatkit: " stringByAppendingString:f]]; n++; }
    }
    [WAPairing appendLog:[NSString stringWithFormat:@"chatkit: %d immagini di fumetti trovate", n]];
  });
}
- (BOOL)application:(UIApplication *)a didFinishLaunchingWithOptions:(NSDictionary *)o {
  _kaTask = UIBackgroundTaskInvalid;
  WAStartStallWatch(); WALogChatKit();
  { NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];            // first launch after an update: forget old login refusals, they must not add up with the new ones
    if ([ud integerForKey:@"wa_lastbuild"] != kWAAppBuild) { [ud removeObjectForKey:@"wa_authfirst"]; [ud removeObjectForKey:@"wa_authn"]; [ud removeObjectForKey:@"wa_authalerted"]; [ud removeObjectForKey:@"wa_authstrike"]; [ud setInteger:kWAAppBuild forKey:@"wa_lastbuild"]; [ud synchronize]; } }
  NSSetUncaughtExceptionHandler(&WAHandleException);
  {
    NSString *dir = [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) objectAtIndex:0];
    NSString *cp = [dir stringByAppendingPathComponent:@"last_crash.txt"];
    strlcpy(sCrashPath, [cp fileSystemRepresentation], sizeof sCrashPath);
    int sigs[5] = {SIGSEGV, SIGBUS, SIGABRT, SIGILL, SIGFPE}, si; for (si = 0; si < 5; si++) signal(sigs[si], WAHandleSignal);
    NSString *prev = [NSString stringWithContentsOfFile:cp encoding:NSUTF8StringEncoding error:NULL];
    if ([prev length]) {                                              // show the previous crash so it can be reported
      [[NSFileManager defaultManager] removeItemAtPath:cp error:NULL];
      [[NSUserDefaults standardUserDefaults] setObject:prev forKey:@"wa_lastcrash"]; [[NSUserDefaults standardUserDefaults] synchronize];
      dispatch_async(dispatch_get_main_queue(), ^{
        UIAlertView *av = [[UIAlertView alloc] initWithTitle:WAT(@"L\u2019app si \u00e8 chiusa inaspettatamente") message:WAT(@"Vuoi copiare il report del crash negli appunti? Poi puoi incollarlo e mandarmelo.") delegate:(id)self cancelButtonTitle:WAT(@"No, grazie") otherButtonTitles:WAT(@"Copia negli appunti"), nil];
        av.tag = 9191; [av show];
      });
    }
  }
  [[AVAudioSession sharedInstance] setCategory:AVAudioSessionCategoryPlayback error:nil];
  if ([a respondsToSelector:@selector(registerUserNotificationSettings:)]) {          // iOS 8+: notifications (messages, calls) need this permission
    UIUserNotificationSettings *uns = [UIUserNotificationSettings settingsForTypes:(UIUserNotificationTypeAlert | UIUserNotificationTypeBadge | UIUserNotificationTypeSound) categories:nil];
    [a registerUserNotificationSettings:uns];
  }
  { NSUserDefaults *tud = [NSUserDefaults standardUserDefaults];       // 2027: ask once whether to use the new iOS 7 theme
    if (a.applicationState != UIApplicationStateBackground && ![tud boolForKey:@"wa_themeasked"] && ![tud boolForKey:@"wa_flat"]) {
      sThemePending = YES;
      self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
      UIViewController *ph = [[UIViewController alloc] init]; ph.view.backgroundColor = [WAUI darkLinen];
      self.window.rootViewController = ph; [self.window makeKeyAndVisible];
      dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        UIAlertView *tv = [[UIAlertView alloc] initWithTitle:WAT(@"Buon 2027!") message:WAT(@"WALegacy ha un nuovo tema in stile iOS 7, moderno e minimale, chiaro o scuro. \u00c8 ancora in beta: non tutte le schermate sono complete. Quale vuoi usare? Puoi cambiarlo quando vuoi da Impostazioni > Aspetto > Tema.") delegate:self cancelButtonTitle:WAT(@"Resta su iOS 6") otherButtonTitles:WAT(@"iOS 7 chiaro"), WAT(@"iOS 7 scuro"), nil];
        tv.tag = 7707; [tv show];
      });
      return YES;
    }
  }
  [self continueLaunch:a];
  return YES;
}
// Second half of the launch (everything that depends on the theme). Runs at once, or after the first-launch theme question.
- (void)continueLaunch:(UIApplication *)a {
  WAInstallClassicLook();
  WAInstallFlatTables();
  UIColor *tint = [WAUI navTint];
  [[UINavigationBar appearance] setTintColor:tint];
  [[UIToolbar appearance] setTintColor:tint];
  [[UISearchBar appearance] setTintColor:tint];
  [WAUI applyFlatAppearance];                                                  // optional iOS 7 look (does nothing unless chosen)

  self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];

  UINavigationController *(^mk)(UIViewController *, NSString *, int) = ^UINavigationController *(UIViewController *vc, NSString *t, int icon) {
    UINavigationController *n = [[UINavigationController alloc] initWithRootViewController:vc];
    n.tabBarItem = [[UITabBarItem alloc] initWithTitle:t image:[WAUI tabIcon:icon] tag:icon];
    [WAUI styleTabItem:n.tabBarItem icon:icon];
    [WAUI styleNavBar:n.navigationBar];
    return n;
  };
  // 4 tabs: Chats, Settings, Profile, Calls.
  self.tabs = [[UITabBarController alloc] init];
  [WAUI styleTabBar:self.tabs.tabBar];
  self.tabs.viewControllers = [NSArray arrayWithObjects:
    mk([[ChatsViewController alloc] init], WAT(@"Chats"), 0),
    mk([[StatusStoriesViewController alloc] init], WAT(@"Status"), 5),
    mk([[SettingsViewController alloc] init], WAT(@"Settings"), 2),
    mk([[ProfileViewController alloc] init], WAT(@"Profile"), 3),
    mk([[CallsViewController alloc] init], WAT(@"Calls"), 4), nil];

  [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(incomingCall:) name:@"WAIncomingCall" object:nil];
  [[WAReachability shared] start];
  [self startBeat];
  [WAContacts load:^(NSArray *c) { [[WAStore shared] refreshNames]; }];                 // address-book names for number chats
  [WAPairing logLoginState];
  if ([WAPairing hasStoredLogin] && ![WAPairing live]) { WAPairing *lp = [[WAPairing alloc] init]; [WAPairing setLive:lp]; [lp start]; }
  _lastNet = [WAReachability shared].kind;
  [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(netChanged:) name:WAReachabilityChanged object:nil];
  UIViewController *root = self.tabs;
  if (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad) {
    UIViewController *empty = [[WAPaneViewController alloc] initWithKind:WAPaneChats];      // "Seleziona una chat" card until a chat is opened
    self.detailNav = [[UINavigationController alloc] initWithRootViewController:empty];
    WASplitContainer *sp = [[WASplitContainer alloc] initWithMaster:self.tabs detail:self.detailNav];
    WASideRail *rail = [[WASideRail alloc] initWithFrame:CGRectMake(0, 0, 62, 768)];
    rail.onSelect = ^(NSInteger t) { [self railSelected:t]; };
    rail.selected = 0;
    sp.rail = rail;
    self.split = sp;
    root = self.split;
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(railBadgeSoon) name:WAStoreChanged object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(archiveModeChanged) name:@"WAArchiveModeChanged" object:nil];
    [self performSelector:@selector(railBadgeNow) withObject:nil afterDelay:1.0];
  }
  self.window.rootViewController = root;
  [self.window makeKeyAndVisible];

  // Started in the background by the WALegacy Background Service: never start a new pairing there (the keychain may not be readable yet).
  if (a.applicationState != UIApplicationStateBackground) [self presentPairingIfNeededTry:0];
  else {
    // Launched straight into the background (WALegacy Background Service, or iOS relaunching a VoIP app after a crash / reboot). applicationDidEnterBackground is NOT
    // delivered in that case, so the silent audio and the 10-minute VoIP keep-alive were never started: iOS suspended the app a few seconds later and the
    // notifications stopped, although the app looked "running". Start them here.
    [WAPairing appendLog:@"background: app avviata in background, attivo la connessione permanente"];
    [WAKeepAlive start];
    [self armKeepAlive];
    __block UIBackgroundTaskIdentifier bg0 = [a beginBackgroundTaskWithExpirationHandler:^{ [a endBackgroundTask:bg0]; bg0 = UIBackgroundTaskInvalid; }];
  }
}
- (void)presentPairingIfNeeded { [self presentPairingIfNeededTry:2]; }
// Right after an update the saved login can be unreadable for a moment (Keychain / preferences not ready): look again twice before showing the Welcome / QR screen.
- (void)presentPairingIfNeededTry:(int)n {
  if (sThemePending) return;                                       // the theme question is still on screen
  if ([WAConnection shared].paired) {
    if (n > 0 && n < 2) { [WAPairing appendLog:@"avvio: login ritrovato al nuovo controllo"]; if (![WAPairing live]) { WAPairing *lp = [[WAPairing alloc] init]; [WAPairing setLive:lp]; [lp start]; } }
    return;
  }
  if (n < 2) {
    [WAPairing appendLog:@"avvio: login non trovato, ricontrollo tra poco prima di mostrare il QR"];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((n == 0 ? 1.5 : 3.0) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [self presentPairingIfNeededTry:n + 1]; });
    return;
  }
  UIViewController *root = self.window.rootViewController;
  if (!root || root.presentedViewController) return;
  QRPairingViewController *p = [[QRPairingViewController alloc] init];
  p.modalPresentationStyle = UIModalPresentationFullScreen;
  [root presentViewController:p animated:NO completion:nil];
}

- (void)applicationWillResignActive:(UIApplication *)app { [[WAStore shared] saveNow]; }
- (void)applicationDidEnterBackground:(UIApplication *)app {
  [[WAStore shared] saveNow];
  // Keep the connection alive: (1) silent audio keeps the app running for hours (Settings > Chats > "Resta attiva in background");
  // (2) in any case ask iOS to wake the app every 10 minutes (VoIP keep-alive), so it reconnects and fetches what is waiting.
  [[WAStore shared] trimMemory];
  [WAKeepAlive start];
  __block UIBackgroundTaskIdentifier bg = [app beginBackgroundTaskWithExpirationHandler:^{ [app endBackgroundTask:bg]; bg = UIBackgroundTaskInvalid; }];
  [self armKeepAlive];
}
// Heartbeat for the background service (walegacyd): while the app is really running this file is touched every 30 s. When iOS has
// suspended the app the file goes stale and the service wakes the app up. The same file also pauses the service (switch "Resta attiva
// in background"): the app writes /var/mobile/walegacy.off with the text "app" when the switch is off, and removes it when it is on.
static NSTimer *sBeatTimer = nil;
- (void)beatTick {
  if (![WAPairing live]) return;
  FILE *f = fopen("/var/mobile/walegacy.beat", "w"); if (f) { fprintf(f, "%ld\n", (long)time(NULL)); fclose(f); }
}
- (void)startBeat {
  if (sBeatTimer) return;
  const char *off = "/var/mobile/walegacy.off";
  if ([WASettings flag:@"keepAlive" def:YES]) {
    FILE *f = fopen(off, "r");
    if (f) { char b[8] = {0}; size_t n = fread(b, 1, 3, f); fclose(f); if (n == 3 && strncmp(b, "app", 3) == 0) unlink(off); }   // only remove a pause that the app itself set
  }
  sBeatTimer = [NSTimer timerWithTimeInterval:30 target:self selector:@selector(beatTick) userInfo:nil repeats:YES];
  [[NSRunLoop mainRunLoop] addTimer:sBeatTimer forMode:NSRunLoopCommonModes];
  [self beatTick];
}
- (void)armKeepAlive {
  UIApplication *app = [UIApplication sharedApplication];
  if (![app respondsToSelector:@selector(setKeepAliveTimeout:handler:)]) return;       // private call: not there on every iOS
  // The handler is stored by iOS and called minutes later: it must be a heap block (copied), never the stack block of this call.
  // A stack block here is invalid by then and crashes the app in the background (SIGSEGV from the keep-alive timer).
  _kaHandler = [^{ [self keepAliveFired]; } copy];
  [app setKeepAliveTimeout:600 handler:_kaHandler];
}
// Runs on the main queue each time iOS wakes the app. Kept small: the work is done outside the handler, and the handler is
// installed again a moment later (not from inside itself), because a crash was reported on iOS 10 after the phone had been in standby.
- (void)keepAliveFired {
  UIApplication *app = [UIApplication sharedApplication];
  [WAPairing appendLog:@"background: risveglio di iOS, controllo i messaggi"];
  [self endKeepAliveTask];
  _kaTask = [app beginBackgroundTaskWithExpirationHandler:^{ [self endKeepAliveTask]; }];
  [[WAPairing live] kick];
  [self performSelector:@selector(armKeepAlive) withObject:nil afterDelay:1.0];
  [self performSelector:@selector(endKeepAliveTask) withObject:nil afterDelay:40.0];
}
- (void)endKeepAliveTask {
  [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(endKeepAliveTask) object:nil];
  if (_kaTask != UIBackgroundTaskInvalid) { [[WAStore shared] saveNow]; UIBackgroundTaskIdentifier t = _kaTask; _kaTask = UIBackgroundTaskInvalid; [[UIApplication sharedApplication] endBackgroundTask:t]; }
}
- (void)applicationWillTerminate:(UIApplication *)app { [[WAStore shared] saveNow]; }
- (void)applicationDidReceiveMemoryWarning:(UIApplication *)app { [WAPairing appendLog:@"avviso di memoria: salvo le chat"]; [[WAStore shared] saveNow]; [[WAStore shared] trimMemory]; }

- (void)toggleFullScreenChat {
  if (!self.split) return;
  self.fullChat = !self.fullChat;
  [(WASplitContainer *)self.split setFull:self.fullChat animated:YES];
}

// iPad side rail: a tap selects that tab of the (hidden) tab bar controller; a second tap on the same item goes back to its first screen.
- (ChatsViewController *)chatsList {
  UIViewController *v = [self.tabs.viewControllers count] ? [self.tabs.viewControllers objectAtIndex:0] : nil;
  if (![v isKindOfClass:[UINavigationController class]] || ![((UINavigationController *)v).viewControllers count]) return nil;
  UIViewController *r = [((UINavigationController *)v).viewControllers objectAtIndex:0];
  return [r isKindOfClass:[ChatsViewController class]] ? (ChatsViewController *)r : nil;
}
// t = a tab-bar index, 10 = archived chats, 11 = starred messages.
- (void)railSelected:(NSInteger)t {
  NSArray *vcs = self.tabs.viewControllers;
  NSInteger tab = (t == 10) ? 0 : (t == 11) ? 2 : t;
  if (tab < 0 || tab >= (NSInteger)[vcs count]) return;
  [self showPaneForRail:t];
  UIViewController *v = [vcs objectAtIndex:tab];
  UINavigationController *nav = [v isKindOfClass:[UINavigationController class]] ? (UINavigationController *)v : nil;
  BOOL same = ((NSInteger)self.tabs.selectedIndex == tab);
  if (!same) self.tabs.selectedIndex = tab;
  if (t == 10) { [nav popToRootViewControllerAnimated:NO]; [[self chatsList] setArchiveMode:YES]; return; }
  if (tab == 0) [[self chatsList] setArchiveMode:NO];
  if (t == 11) {                                                  // starred messages: on top of the Settings list, like the row in Settings
    [nav popToRootViewControllerAnimated:NO];
    [nav pushViewController:WAMakeStarredViewController() animated:YES];
    return;
  }
  if (same) [nav popToRootViewControllerAnimated:YES];            // a second tap on the same item goes back to its first screen
}
// iPad: what the big pane on the right shows for a rail item (t = a tab index, 10 = archived chats, 11 = starred messages).
// Chats and Archived keep the chat that is open, or bring back the one that was open before; every other item replaces the chat with its own card
// (the chat waits in heldChat until the user is back on the chat list).
- (void)showPaneForRail:(NSInteger)t {
  if (!self.split || !self.detailNav) return;
  UIViewController *root = [self.detailNav.viewControllers count] ? [self.detailNav.viewControllers objectAtIndex:0] : nil;
  BOOL chatShown = [root isKindOfClass:[ChatViewController class]];
  if (t == 0 || t == 10) {
    if (chatShown) return;                                                       // a chat is open: it stays next to the list
    WAChat *h = self.heldChat;
    if (h) { self.heldChat = nil; [self openChat:h]; return; }                  // back from Status / Calls ...: the chat that was open comes back
  }
  WAPaneKind want = WAPaneKindForRail(t);
  if ([root isKindOfClass:[WAPaneViewController class]] && [(WAPaneViewController *)root kind] == want) return;   // this card is already showing
  if (chatShown) { self.heldChat = self.openedChat; self.openedChat = nil; [self hideInfoPanel]; }
  [self.detailNav setViewControllers:[NSArray arrayWithObject:[[WAPaneViewController alloc] initWithKind:want]] animated:NO];
}
// The archive can also be opened from the list itself: keep the rail highlight in step.
- (void)archiveModeChanged {
  if (![self.split isKindOfClass:[WASplitContainer class]] || self.tabs.selectedIndex != 0) return;
  BOOL arch = [[self chatsList] archiveMode];
  ((WASplitContainer *)self.split).rail.selected = arch ? 10 : 0;
  [self showPaneForRail:arch ? 10 : 0];                                        // no chat open: the card on the right follows (Chats / Archived)
}
- (void)railBadgeSoon {
  [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(railBadgeNow) object:nil];
  [self performSelector:@selector(railBadgeNow) withObject:nil afterDelay:0.8];
}
- (void)railBadgeNow {
  if (![self.split isKindOfClass:[WASplitContainer class]]) return;
  [((WASplitContainer *)self.split).rail setUnread:[[WAStore shared] totalUnread]];
}

// iPad: contact info in a column on the right of the chat (the chat gets narrower in landscape, the column slides over it in portrait).
- (void)showInfoForChat:(WAChat *)chat writeShortcut:(BOOL)ws {
  if (!self.split || !chat) return;
  WASplitContainer *sp = (WASplitContainer *)self.split;
  ContactInfoViewController *v = [[ContactInfoViewController alloc] initWithChat:chat];
  v.writeShortcut = ws; v.inPanel = YES;
  UINavigationController *n = [[UINavigationController alloc] initWithRootViewController:v];
  self.infoChat = chat;
  [sp showInfo:n animated:YES];
}
- (void)toggleInfoForChat:(WAChat *)chat {
  WASplitContainer *sp = (WASplitContainer *)self.split;
  if (sp.info && self.infoChat == chat) { [self hideInfoPanel]; return; }
  [self showInfoForChat:chat writeShortcut:NO];
}
- (void)hideInfoPanel {
  self.infoChat = nil;
  if (self.split) [(WASplitContainer *)self.split hideInfoAnimated:YES];
}
// Another chat was opened while the column is showing: it follows to that chat (done one run-loop turn later, the tap may have come from inside the column).
- (void)refreshInfoPanel {
  WASplitContainer *sp = (WASplitContainer *)self.split;
  if (!sp.info || !self.openedChat || self.infoChat == self.openedChat) return;
  [self showInfoForChat:self.openedChat writeShortcut:NO];
}

- (void)showEmptyDetail {
  if (!self.split) return;
  self.openedChat = nil; self.heldChat = nil; [self hideInfoPanel];
  NSInteger sel = [self.split isKindOfClass:[WASplitContainer class]] ? ((WASplitContainer *)self.split).rail.selected : 0;
  UIViewController *empty = [[WAPaneViewController alloc] initWithKind:WAPaneKindForRail(sel)];
  [self.detailNav setViewControllers:[NSArray arrayWithObject:empty] animated:NO];
}

// Opens a chat on top of the current screen (so Back returns to where you were, e.g. the group info).
- (void)pushChat:(WAChat *)chat {
  if (!chat) return;
  if (self.split) { [self openChat:chat]; return; }
  UINavigationController *n = [self.tabs.viewControllers count] ? [self.tabs.viewControllers objectAtIndex:0] : nil;
  if (![n isKindOfClass:[UINavigationController class]]) { [self openChat:chat]; return; }
  [n pushViewController:[[ChatViewController alloc] initWithChat:chat] animated:YES];
}

- (void)openChat:(WAChat *)chat {
  if (!chat) return;
  ChatViewController *vc = [[ChatViewController alloc] initWithChat:chat];
  if (self.split) {
    [self.detailNav setViewControllers:[NSArray arrayWithObject:vc] animated:NO];
    self.openedChat = chat; self.heldChat = nil;
    if (((WASplitContainer *)self.split).info) [self performSelector:@selector(refreshInfoPanel) withObject:nil afterDelay:0];
    return;
  }
  if ([self.tabs.viewControllers count] == 0) return;
  self.tabs.selectedIndex = 0;                                   // chats always open from the Chats tab
  UINavigationController *n = [self.tabs.viewControllers objectAtIndex:0];
  if (![n isKindOfClass:[UINavigationController class]] || [n.viewControllers count] == 0) return;
  [n dismissViewControllerAnimated:NO completion:nil];
  // Never stack two chats: keep [Chats list, this chat].
  [n setViewControllers:[NSArray arrayWithObjects:[n.viewControllers objectAtIndex:0], vc, nil] animated:YES];
}

- (void)authRejectedAlert {
  static BOOL shown = NO; if (shown || [UIApplication sharedApplication].applicationState != UIApplicationStateActive) return; shown = YES;
  UIAlertView *av = [[UIAlertView alloc] initWithTitle:WAT(@"WhatsApp rifiuta l\u2019accesso") message:WAT(@"Il server rifiuta il login pi\u00f9 volte di seguito. Se hai scollegato WALegacy dal telefono (Dispositivi collegati) devi rifare il collegamento con il QR. Altrimenti aspetta: spesso passa da solo.") delegate:self cancelButtonTitle:WAT(@"Aspetta") otherButtonTitles:WAT(@"Rifai il collegamento"), nil];
  av.tag = 9303; [av show];
}
- (void)alertView:(UIAlertView *)av clickedButtonAtIndex:(NSInteger)i {
  if (av.tag == 7707) {                                                // first-launch theme question
    [[NSUserDefaults standardUserDefaults] setBool:YES forKey:@"wa_themeasked"];
    [WAUI setThemeMode:(i == av.cancelButtonIndex ? 0 : (i == av.cancelButtonIndex + 1 ? 1 : 2))];
    sThemePending = NO;
    [self continueLaunch:[UIApplication sharedApplication]];
    return;
  }
  if (av.tag == 4406) {                                                // theme changed in Settings: close the app, it starts with the new look
    if (i != av.cancelButtonIndex) { [[WAStore shared] saveNow]; [[NSUserDefaults standardUserDefaults] synchronize]; exit(0); }
    return;
  }
  if (av.tag == 9303 && i != av.cancelButtonIndex) { [[WAPairing live] relinkNow]; [self performSelector:@selector(presentPairingIfNeeded) withObject:nil afterDelay:0.6]; }
  if (av.tag == 9302 && i != av.cancelButtonIndex && [sWAUpdateURL length]) [[UIApplication sharedApplication] openURL:[NSURL URLWithString:sWAUpdateURL]];
  if (av.tag == 9191 && i != av.cancelButtonIndex) {
    NSString *c = [[NSUserDefaults standardUserDefaults] objectForKey:@"wa_lastcrash"];
    if ([c length]) [UIPasteboard generalPasteboard].string = [NSString stringWithFormat:@"WALegacy crash report\n%@", c];
  }
}

- (void)applicationDidBecomeActive:(UIApplication *)app {
  { static BOOL obs = NO; if (!obs) { obs = YES; [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(authRejectedAlert) name:@"WAAuthRejectedAlert" object:nil]; } }
  WACheckForUpdate(NO);
  [[WAStatusStore shared] purgeExpired];
  app.applicationIconBadgeNumber = 0; [[WAPairing live] kick]; [self presentPairingIfNeeded];
  [[NSNotificationCenter defaultCenter] postNotificationName:WAStoreChanged object:nil];         // show what arrived in the background right away
}
- (void)applicationWillEnterForeground:(UIApplication *)app { [WAKeepAlive stop]; [[WAPairing live] kick]; }

// iOS 8+: what the user really allowed. If it is "none" nothing is ever displayed, whatever the app does: the log says so.
- (void)application:(UIApplication *)app didRegisterUserNotificationSettings:(UIUserNotificationSettings *)s {
  NSUInteger t = (NSUInteger)[s types];
  [WAPairing appendLog:[NSString stringWithFormat:@"notifiche: permessi di iOS = %@%@%@%@", (t & UIUserNotificationTypeAlert) ? @"avviso " : @"", (t & UIUserNotificationTypeSound) ? @"suono " : @"", (t & UIUserNotificationTypeBadge) ? @"badge" : @"", t ? @"" : @"NESSUNO (disattivate in Impostazioni > Notifiche > WALegacy)"]];
}

- (void)application:(UIApplication *)app didReceiveLocalNotification:(UILocalNotification *)n {
  NSString *cid = [n.userInfo objectForKey:@"chatId"];
  WAChat *c = cid ? [[WAStore shared] chatWithId:cid] : nil;
  if (c && app.applicationState != UIApplicationStateActive) [self openChat:c];
}

- (void)application:(UIApplication *)app didRegisterForRemoteNotificationsWithDeviceToken:(NSData *)token {
  [WASettings setString:[token description] key:@"apnsToken"];
  NSLog(@"APNs device token: %@", token);   // hand this to your push provider
}
- (void)application:(UIApplication *)app didFailToRegisterForRemoteNotificationsWithError:(NSError *)err {
  NSLog(@"APNs registration failed: %@", err);
}

- (void)incomingCall:(NSNotification *)n {
  UIViewController *top = self.window.rootViewController;
  while (top.presentedViewController) {
    if ([top.presentedViewController isKindOfClass:[CallViewController class]]) return;   // already on a call
    top = top.presentedViewController;
  }
  NSDictionary *u = [n userInfo];
  if ([UIApplication sharedApplication].applicationState != UIApplicationStateActive) {          // app in the background: ring with a notification
    NSString *kind = [([[u objectForKey:@"video"] boolValue] ? WAT(@"Video call") : WAT(@"Audio call")) lowercaseString];
    UILocalNotification *ln = [[UILocalNotification alloc] init];
    ln.alertBody = [NSString stringWithFormat:@"%@: %@", [u objectForKey:@"name"], [NSString stringWithFormat:WAT(@"Incoming %@"), kind]];
    ln.soundName = UILocalNotificationDefaultSoundName;
    [[UIApplication sharedApplication] presentLocalNotificationNow:ln];
  }
  CallViewController *cv = [[CallViewController alloc] initWithName:[u objectForKey:@"name"] video:[[u objectForKey:@"video"] boolValue] incoming:YES];
  cv.callId = [u objectForKey:@"callId"]; cv.callCreator = [u objectForKey:@"creator"];
  [top presentViewController:cv animated:YES completion:nil];
}
@end
