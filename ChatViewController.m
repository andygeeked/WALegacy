// Copyright (c) 2026 AndyOldTech (andygeeked). All Rights Reserved.
#import "ChatViewController.h"
#import "WAUI.h"
#import "WAViews.h"
#import "AppDelegate.h"
#import "ListViewControllers.h"
#import "MediaViewControllers.h"
#import "ExtraViewControllers.h"
#import "WAEmoji.h"
#import "WAPairing.h"
#import "WAIcons.h"
#import "WAMultiPicker.h"
#import "WAMedia.h"
#import <AVFoundation/AVFoundation.h>
#import <CoreMedia/CoreMedia.h>
#import <AudioToolbox/AudioToolbox.h>
#import <MediaPlayer/MediaPlayer.h>
#import <CoreLocation/CoreLocation.h>
#import <AddressBook/AddressBook.h>
#import <AddressBookUI/AddressBookUI.h>
#import <QuartzCore/QuartzCore.h>
#import <MobileCoreServices/MobileCoreServices.h>
#import <AssetsLibrary/AssetsLibrary.h>

enum { kSheetAttach = 1, kSheetMessage = 3, kSheetDelete = 4, kSheetLinks = 5, kSheetClear = 6 };

@interface WALinkPreview : NSObject
+ (NSArray *)linkResults:(NSString *)t;
@end

static NSArray *LinksIn(NSString *t) {
  if ([t length] < 4) return nil;
  NSMutableArray *a = [NSMutableArray array];
  for (NSTextCheckingResult *r in [WALinkPreview linkResults:t]) [a addObject:r.URL];
  return a;
}


// Opening a link: when more than one browser is installed, ask which one to use.
@interface WALinkOpener : NSObject <UIActionSheetDelegate> { NSURL *_url; NSMutableArray *_opts; }
+ (void)open:(NSURL *)url;
@end
@implementation WALinkOpener
static WALinkOpener *sOpener;
static NSArray *WAInstalledBrowsers(void) {          // [name, scheme prefix, mode]: scans /Applications and /var/mobile/Applications once
  static NSArray *res = nil; if (res) return res;
  NSMutableArray *out = [NSMutableArray array]; NSFileManager *fm = [NSFileManager defaultManager]; NSMutableArray *apps = [NSMutableArray array];
  for (NSString *n in [fm contentsOfDirectoryAtPath:@"/Applications" error:NULL]) if ([n hasSuffix:@".app"]) [apps addObject:[@"/Applications" stringByAppendingPathComponent:n]];
  for (NSString *d in [fm contentsOfDirectoryAtPath:@"/var/mobile/Applications" error:NULL]) {
    NSString *base = [@"/var/mobile/Applications" stringByAppendingPathComponent:d];
    for (NSString *n in [fm contentsOfDirectoryAtPath:base error:NULL]) if ([n hasSuffix:@".app"]) [apps addObject:[base stringByAppendingPathComponent:n]];
  }
  for (NSString *ap in apps) {
    NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:[ap stringByAppendingPathComponent:@"Info.plist"]]; if (!info) continue;
    NSString *bid = [info objectForKey:@"CFBundleIdentifier"]; if (![bid length] || [bid hasPrefix:@"com.apple."] || [bid hasPrefix:@"com.googlecode"]) continue;
    NSString *nm = [info objectForKey:@"CFBundleDisplayName"]; if (![nm length]) nm = [info objectForKey:@"CFBundleName"]; if (![nm length]) continue;
    BOOL named = [[nm lowercaseString] rangeOfString:@"yozora"].location != NSNotFound || [[bid lowercaseString] rangeOfString:@"yozora"].location != NSNotFound;
    NSString *pre = nil, *mode = nil, *any = nil;
    for (NSDictionary *t in [info objectForKey:@"CFBundleURLTypes"]) for (NSString *s in [t objectForKey:@"CFBundleURLSchemes"]) {
      NSString *l = [s lowercaseString]; if (![l length]) continue; if (!any) any = s;
      if (([l hasSuffix:@"http"] || [l hasSuffix:@"-http"]) && ![l isEqualToString:@"http"]) { pre = s; mode = @"http"; }
    }
    if (!pre && named && any) { pre = any; mode = @"full"; }
    if (pre) [out addObject:[NSArray arrayWithObjects:nm, pre, mode, nil]];
  }
  res = out; return res;
}
static NSURL *WithScheme(NSURL *u, NSString *http, NSString *https) {
  NSString *s = [u absoluteString]; NSString *sc = [[u scheme] lowercaseString];
  if ([sc isEqualToString:@"https"]) return [NSURL URLWithString:[https stringByAppendingString:[s substringFromIndex:[@"https" length]]]];
  if ([sc isEqualToString:@"http"]) return [NSURL URLWithString:[http stringByAppendingString:[s substringFromIndex:[@"http" length]]]];
  return nil;
}
+ (void)open:(NSURL *)url {
  if (!url) return;
  UIApplication *app = [UIApplication sharedApplication];
  NSMutableArray *opts = [NSMutableArray array];      // each: @[title, NSURL]
  BOOL web = [[[url scheme] lowercaseString] isEqualToString:@"http"] || [[[url scheme] lowercaseString] isEqualToString:@"https"];
  if (web) {
    [opts addObject:[NSArray arrayWithObjects:@"Safari", url, nil]];
    NSURL *u;
    u = WithScheme(url, @"googlechrome", @"googlechromes"); if (u && [app canOpenURL:u]) [opts addObject:[NSArray arrayWithObjects:@"Chrome", u, nil]];
    NSString *enc = (__bridge_transfer NSString *)CFURLCreateStringByAddingPercentEscapes(NULL, (__bridge CFStringRef)[url absoluteString], NULL, CFSTR(":/?#[]@!$&'()*+,;="), kCFStringEncodingUTF8);
    u = [NSURL URLWithString:[@"firefox://open-url?url=" stringByAppendingString:enc ? enc : @""]]; if ([app canOpenURL:u]) [opts addObject:[NSArray arrayWithObjects:@"Firefox", u, nil]];
    u = WithScheme(url, @"opera-http", @"opera-https"); if (u && [app canOpenURL:u]) [opts addObject:[NSArray arrayWithObjects:@"Opera", u, nil]];
    u = [NSURL URLWithString:[@"dolphin://" stringByAppendingString:[url absoluteString]]]; if ([app canOpenURL:u]) [opts addObject:[NSArray arrayWithObjects:@"Dolphin", u, nil]];
    u = [NSURL URLWithString:[@"ucbrowser://" stringByAppendingString:[url absoluteString]]]; if ([app canOpenURL:u]) [opts addObject:[NSArray arrayWithObjects:@"UC Browser", u, nil]];
    u = [NSURL URLWithString:[@"mercury://" stringByAppendingString:[url absoluteString]]]; if ([app canOpenURL:u]) [opts addObject:[NSArray arrayWithObjects:@"Mercury", u, nil]];
  }
  if (web) {                                          // browsers found by reading the installed apps' Info.plist (they register schemes like "name-http")
    NSString *full = [url absoluteString], *sc = [[url scheme] lowercaseString]; NSMutableSet *have = [NSMutableSet set]; for (NSArray *o in opts) [have addObject:[o objectAtIndex:0]];
    for (NSArray *b in WAInstalledBrowsers()) {
      NSString *nm = [b objectAtIndex:0], *pre = [b objectAtIndex:1], *mode = [b objectAtIndex:2]; if ([have containsObject:nm]) continue;
      NSURL *u = nil;
      if ([mode isEqualToString:@"full"]) u = [NSURL URLWithString:[pre stringByAppendingString:[@"://" stringByAppendingString:full]]];
      else u = [NSURL URLWithString:[([sc isEqualToString:@"https"] ? [pre stringByAppendingString:@"s"] : pre) stringByAppendingString:[full substringFromIndex:[sc length]]]];
      if (u) { [opts addObject:[NSArray arrayWithObjects:nm, u, nil]]; [have addObject:nm]; }
    }
  }
  if ([opts count] <= 1) { [app openURL:url]; return; }
  sOpener = [[WALinkOpener alloc] init]; sOpener->_url = url; sOpener->_opts = opts;
  UIActionSheet *s = [[UIActionSheet alloc] initWithTitle:WAT(@"Apri con") delegate:sOpener cancelButtonTitle:nil destructiveButtonTitle:nil otherButtonTitles:nil];
  for (NSArray *o in opts) [s addButtonWithTitle:[o objectAtIndex:0]];
  [s addButtonWithTitle:WAT(@"Copia link")];
  s.cancelButtonIndex = [s addButtonWithTitle:WAT(@"Cancel")];
  UIWindow *w = [UIApplication sharedApplication].keyWindow;
  [s showInView:w];
}
- (void)actionSheet:(UIActionSheet *)s clickedButtonAtIndex:(NSInteger)i {
  NSURL *u = _url; NSArray *o = _opts; sOpener = nil;
  if (i == s.cancelButtonIndex || i < 0) return;
  if (i < (NSInteger)[o count]) [[UIApplication sharedApplication] openURL:[[o objectAtIndex:i] objectAtIndex:1]];
  else [UIPasteboard generalPasteboard].string = [u absoluteString];
}
@end

static const CGFloat kBarH = 44;
static const CGFloat kReplyH = 44;
static const CGFloat kUnknownH = 46;
static const CGFloat kRightW = 124;       // video + call + picture container in the navigation bar

// Chat picker for forwarding: your chats (not the address book), most recent first, with a search field.
@interface WAChatPickerViewController : UITableViewController <UISearchBarDelegate> {
  NSArray *_all, *_shown; UISearchBar *_sb;
}
@property (nonatomic, copy) void (^chatHandler)(WAChat *chat);
@end
@implementation WAChatPickerViewController
- (id)init {
  self = [super initWithStyle:UITableViewStylePlain];
  if (self) {
    self.title = WAT(@"Inoltra a\u2026");
    NSMutableArray *a = [NSMutableArray array]; for (WAChat *ch in [WAStore shared].chats) if (![ch.chatId isEqualToString:@"welcome"]) [a addObject:ch];
    _all = [a sortedArrayUsingComparator:^NSComparisonResult(id x, id y) { return [[y lastDate] compare:[x lastDate]]; }]; _shown = _all;
  }
  return self;
}
- (void)viewDidLoad {
  [super viewDidLoad];
  _sb = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, 320, 44)]; _sb.delegate = self; _sb.tintColor = [WAUI navTint]; self.tableView.tableHeaderView = _sb;
  self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:WAT(@"Annulla") style:UIBarButtonItemStyleBordered target:self action:@selector(cancel)];
}
- (void)cancel { [self.presentingViewController dismissViewControllerAnimated:YES completion:nil]; }
- (void)searchBar:(UISearchBar *)b textDidChange:(NSString *)t {
  if (![t length]) _shown = _all;
  else { NSMutableArray *a = [NSMutableArray array]; for (WAChat *ch in _all) if ([ch.name rangeOfString:t options:NSCaseInsensitiveSearch].location != NSNotFound) [a addObject:ch]; _shown = a; }
  [self.tableView reloadData];
}
- (void)searchBarSearchButtonClicked:(UISearchBar *)b { [b resignFirstResponder]; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return [_shown count]; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
  UITableViewCell *c = [t dequeueReusableCellWithIdentifier:@"fc"];
  if (!c) c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"fc"];
  WAChat *ch = [_shown objectAtIndex:ip.row];
  c.textLabel.text = ch.name; c.textLabel.font = [UIFont boldSystemFontOfSize:16];
  c.detailTextLabel.text = ch.isGroup ? WAT(@"Gruppo") : ch.phone;
  UIImage *ph = ch.groupPhoto; if (!ph && !ch.isGroup && [ch.phone length]) ph = [WAStore personPhotoForPhone:ch.phone];
  if (ph) {                                                   // square 40pt rounded thumbnail, drawn once per row
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(40, 40), NO, 0);
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, 40, 40) cornerRadius:([WAUI flatTheme] ? 20 : 6)] addClip];
    CGFloat k = MAX(40 / ph.size.width, 40 / ph.size.height);
    [ph drawInRect:CGRectMake((40 - ph.size.width * k) / 2, (40 - ph.size.height * k) / 2, ph.size.width * k, ph.size.height * k)];
    c.imageView.image = UIGraphicsGetImageFromCurrentImageContext(); UIGraphicsEndImageContext();
  } else c.imageView.image = [WAUI avatarForName:ch.name size:40];
  return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
  WAChat *ch = [_shown objectAtIndex:ip.row]; void (^h)(WAChat *) = self.chatHandler;
  [self.presentingViewController dismissViewControllerAnimated:YES completion:^{ if (h) h(ch); }];
}
- (BOOL)shouldAutorotateToInterfaceOrientation:(UIInterfaceOrientation)o { return YES; }
@end

// ---- File picker for sending documents: shortcuts first, then plain folder browsing (the app is installed as a system app, so it can read the whole /var/mobile).
@interface WAFilePickerViewController : UITableViewController {
  NSString *_dir; NSArray *_items;
}
@property (nonatomic, copy) void (^pickHandler)(NSString *path);
- (id)initWithPath:(NSString *)path;
@end
@implementation WAFilePickerViewController
- (id)initWithPath:(NSString *)path {
  self = [super initWithStyle:UITableViewStylePlain];
  if (self) {
    _dir = [path copy];
    if (!_dir) {
      self.title = WAT(@"Scegli un file");
      NSString *docs = [WASettings documentsPath];
      NSMutableArray *a = [NSMutableArray array]; NSFileManager *fm = [NSFileManager defaultManager];
      NSArray *cand = [NSArray arrayWithObjects:
        [NSArray arrayWithObjects:WAT(@"Scaricati da WALegacy"), [docs stringByAppendingPathComponent:@"WALegacy Downloads"], nil],
        [NSArray arrayWithObjects:WAT(@"Documenti dell\u2019app"), docs, nil],
        [NSArray arrayWithObjects:WAT(@"Download (Safari)"), @"/var/mobile/Media/Downloads", nil],
        [NSArray arrayWithObjects:WAT(@"Media e foto"), @"/var/mobile/Media", nil],
        [NSArray arrayWithObjects:WAT(@"Cartella utente"), @"/var/mobile", nil], nil];
      for (NSArray *c in cand) { BOOL d = NO; if ([fm fileExistsAtPath:[c objectAtIndex:1] isDirectory:&d] && d) [a addObject:c]; }
      _items = a;
    } else {
      self.title = [_dir lastPathComponent];
      NSFileManager *fm = [NSFileManager defaultManager];
      NSArray *names = [[fm contentsOfDirectoryAtPath:_dir error:NULL] sortedArrayUsingSelector:@selector(localizedCaseInsensitiveCompare:)];
      NSMutableArray *dirs = [NSMutableArray array], *files = [NSMutableArray array];
      for (NSString *n in names) {
        if ([n hasPrefix:@"."]) continue;
        NSString *full = [_dir stringByAppendingPathComponent:n]; BOOL d = NO; [fm fileExistsAtPath:full isDirectory:&d];
        [(d ? dirs : files) addObject:[NSArray arrayWithObjects:n, full, [NSNumber numberWithBool:d], nil]];
      }
      [dirs addObjectsFromArray:files]; _items = dirs;
    }
  }
  return self;
}
- (void)viewDidLoad {
  [super viewDidLoad];
  if (!_dir) self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:WAT(@"Annulla") style:UIBarButtonItemStyleBordered target:self action:@selector(cancel)];
}
- (void)cancel { [self.presentingViewController dismissViewControllerAnimated:YES completion:nil]; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return [_items count]; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
  UITableViewCell *c = [t dequeueReusableCellWithIdentifier:@"fp"];
  if (!c) c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"fp"];
  NSArray *it = [_items objectAtIndex:ip.row];
  BOOL isDir = !_dir || [[it objectAtIndex:2] boolValue];
  c.textLabel.text = [it objectAtIndex:0]; c.textLabel.font = [UIFont boldSystemFontOfSize:15];
  c.accessoryType = isDir ? UITableViewCellAccessoryDisclosureIndicator : UITableViewCellAccessoryNone;
  if (isDir) c.detailTextLabel.text = nil;
  else { unsigned int sz = (unsigned int)MIN([[[[NSFileManager defaultManager] attributesOfItemAtPath:[it objectAtIndex:1] error:NULL] objectForKey:NSFileSize] unsignedLongLongValue], 4000000000ULL); c.detailTextLabel.text = sz >= 1048576 ? [NSString stringWithFormat:@"%.1f MB", sz / 1048576.0] : [NSString stringWithFormat:@"%.0f KB", sz / 1024.0]; }
  return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
  [t deselectRowAtIndexPath:ip animated:YES];
  NSArray *it = [_items objectAtIndex:ip.row];
  BOOL isDir = !_dir || [[it objectAtIndex:2] boolValue];
  NSString *path = [it objectAtIndex:1];
  if (isDir) {
    WAFilePickerViewController *v = [[WAFilePickerViewController alloc] initWithPath:path]; v.pickHandler = self.pickHandler;
    if (!_dir) v.title = [it objectAtIndex:0];
    [self.navigationController pushViewController:v animated:YES];
  } else {
    void (^h)(NSString *) = self.pickHandler;
    [self.navigationController.presentingViewController dismissViewControllerAnimated:YES completion:^{ if (h) h(path); }];
  }
}
- (BOOL)shouldAutorotateToInterfaceOrientation:(UIInterfaceOrientation)o { return YES; }
@end

static NSString *DocMimeFor(NSString *name) {
  NSString *e = [[name pathExtension] lowercaseString];
  NSDictionary *m = [NSDictionary dictionaryWithObjectsAndKeys:
    @"application/pdf", @"pdf", @"application/zip", @"zip", @"application/vnd.rar", @"rar", @"application/x-7z-compressed", @"7z",
    @"application/msword", @"doc", @"application/vnd.openxmlformats-officedocument.wordprocessingml.document", @"docx",
    @"application/vnd.ms-excel", @"xls", @"application/vnd.openxmlformats-officedocument.spreadsheetml.sheet", @"xlsx",
    @"application/vnd.ms-powerpoint", @"ppt", @"application/vnd.openxmlformats-officedocument.presentationml.presentation", @"pptx",
    @"text/plain", @"txt", @"text/csv", @"csv", @"audio/mpeg", @"mp3", @"image/jpeg", @"jpg", @"image/png", @"png", @"video/mp4", @"mp4", nil];
  NSString *r = [m objectForKey:e]; return r ? r : @"application/octet-stream";
}

@interface ChatViewController () <UITableViewDataSource, UITableViewDelegate, UITextFieldDelegate,
  UIActionSheetDelegate, UIImagePickerControllerDelegate, UINavigationControllerDelegate, UIPopoverControllerDelegate,
  MPMediaPickerControllerDelegate, CLLocationManagerDelegate, ABNewPersonViewControllerDelegate, WAEmojiPanelDelegate, UIGestureRecognizerDelegate, UIDocumentInteractionControllerDelegate, UISearchBarDelegate, UIAlertViewDelegate>
@end

@interface WAPollViewController : UITableViewController <UITextFieldDelegate>
@property (nonatomic, copy) void (^completion)(NSString *, NSArray *);
@end
@implementation WAPollViewController {
  NSMutableArray *_opts;           // option texts (2...8)
  NSString *_question;
}
- (id)init {
  self = [super initWithStyle:UITableViewStyleGrouped];
  if (self) { self.title = WAT(@"Nuovo sondaggio"); _opts = [NSMutableArray arrayWithObjects:@"", @"", nil]; _question = @""; }
  return self;
}
- (void)viewDidLoad {
  [super viewDidLoad];
  self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:WAT(@"Annulla") style:UIBarButtonItemStyleBordered target:self action:@selector(cancel)];
  self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:WAT(@"Invia") style:UIBarButtonItemStyleDone target:self action:@selector(send)];
  self.tableView.rowHeight = 46;
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return 2; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return s == 0 ? 1 : (NSInteger)[_opts count] + ([_opts count] < 8 ? 1 : 0); }
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s { return s == 0 ? WAT(@"Domanda") : WAT(@"Opzioni"); }
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s { return s == 1 ? WAT(@"Chi riceve il sondaggio può votare toccando un'opzione. Servono almeno due opzioni.") : nil; }
- (UITextField *)fieldWithTag:(NSInteger)tag text:(NSString *)txt placeholder:(NSString *)ph {
  UITextField *f = [[UITextField alloc] initWithFrame:CGRectMake(14, 0, 270, 46)];
  f.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight; f.font = [UIFont systemFontOfSize:17];
  f.placeholder = ph; f.text = txt; f.tag = tag; f.delegate = self; f.returnKeyType = UIReturnKeyNext; f.clearButtonMode = UITextFieldViewModeWhileEditing;
  f.contentVerticalAlignment = UIControlContentVerticalAlignmentCenter; f.backgroundColor = [UIColor clearColor]; f.textColor = [UIColor blackColor];
  [f addTarget:self action:@selector(changed:) forControlEvents:UIControlEventEditingChanged];
  return f;
}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
  BOOL add = (ip.section == 1 && (NSUInteger)ip.row >= [_opts count]);
  NSString *rid = add ? @"add" : (ip.section == 0 ? @"q" : @"o");
  UITableViewCell *c = [t dequeueReusableCellWithIdentifier:rid];
  if (!c) { c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:rid]; c.selectionStyle = add ? UITableViewCellSelectionStyleBlue : UITableViewCellSelectionStyleNone; }
  for (UIView *v in [c.contentView.subviews copy]) if ([v isKindOfClass:[UITextField class]]) [v removeFromSuperview];
  if (add) { c.textLabel.text = WAT(@"Aggiungi opzione"); c.textLabel.textColor = [UIColor colorWithRed:0.22 green:0.33 blue:0.53 alpha:1]; c.textLabel.font = [UIFont boldSystemFontOfSize:16]; c.imageView.image = nil; return c; }
  c.textLabel.text = nil;
  UITextField *f = ip.section == 0 ? [self fieldWithTag:100 text:_question placeholder:WAT(@"Fai una domanda")] : [self fieldWithTag:200 + ip.row text:[_opts objectAtIndex:ip.row] placeholder:[NSString stringWithFormat:WAT(@"Opzione %d"), (int)ip.row + 1]];
  f.frame = c.contentView.bounds; f.frame = CGRectMake(14, 0, c.contentView.bounds.size.width - 20, c.contentView.bounds.size.height);
  [c.contentView addSubview:f];
  return c;
}
- (BOOL)tableView:(UITableView *)t canEditRowAtIndexPath:(NSIndexPath *)ip { return ip.section == 1 && (NSUInteger)ip.row < [_opts count] && [_opts count] > 2; }
- (UITableViewCellEditingStyle)tableView:(UITableView *)t editingStyleForRowAtIndexPath:(NSIndexPath *)ip { return [self tableView:t canEditRowAtIndexPath:ip] ? UITableViewCellEditingStyleDelete : UITableViewCellEditingStyleNone; }
- (void)tableView:(UITableView *)t commitEditingStyle:(UITableViewCellEditingStyle)es forRowAtIndexPath:(NSIndexPath *)ip {
  if (es != UITableViewCellEditingStyleDelete) return;
  [self.view endEditing:YES]; [_opts removeObjectAtIndex:ip.row]; [t reloadData];
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
  [t deselectRowAtIndexPath:ip animated:YES];
  if (ip.section == 1 && (NSUInteger)ip.row >= [_opts count] && [_opts count] < 8) {
    [self.view endEditing:YES]; [_opts addObject:@""]; [t reloadData];
    UITableViewCell *c = [t cellForRowAtIndexPath:[NSIndexPath indexPathForRow:[_opts count] - 1 inSection:1]];
    for (UIView *v in c.contentView.subviews) if ([v isKindOfClass:[UITextField class]]) [v becomeFirstResponder];
  }
}
- (void)changed:(UITextField *)f {
  if (f.tag == 100) _question = f.text ? f.text : @"";
  else if (f.tag >= 200 && (NSUInteger)(f.tag - 200) < [_opts count]) [_opts replaceObjectAtIndex:f.tag - 200 withObject:f.text ? f.text : @""];
}
- (BOOL)textFieldShouldReturn:(UITextField *)f {
  UITableView *t = self.tableView; NSInteger nextTag = f.tag == 100 ? 200 : f.tag + 1;
  NSUInteger oi = (NSUInteger)(nextTag - 200);
  if (oi < [_opts count]) { UITableViewCell *c = [t cellForRowAtIndexPath:[NSIndexPath indexPathForRow:oi inSection:1]]; for (UIView *v in c.contentView.subviews) if ([v isKindOfClass:[UITextField class]]) { [v becomeFirstResponder]; return NO; } }
  [f resignFirstResponder]; return NO;
}
- (void)viewDidAppear:(BOOL)a {
  [super viewDidAppear:a];
  UITableViewCell *c = [self.tableView cellForRowAtIndexPath:[NSIndexPath indexPathForRow:0 inSection:0]];
  for (UIView *v in c.contentView.subviews) if ([v isKindOfClass:[UITextField class]]) [v becomeFirstResponder];
}
- (void)cancel { [self.view endEditing:YES]; [self dismissViewControllerAnimated:YES completion:nil]; }
- (void)send {
  [self.view endEditing:YES];
  NSCharacterSet *ws = [NSCharacterSet whitespaceAndNewlineCharacterSet];
  NSString *q = [_question stringByTrimmingCharactersInSet:ws];
  NSMutableArray *o = [NSMutableArray array];
  for (NSString *x in _opts) { NSString *tt = [x stringByTrimmingCharactersInSet:ws]; if ([tt length]) [o addObject:tt]; }
  if (![q length] || [o count] < 2) { [WAUI alert:WAT(@"Scrivi una domanda e almeno due opzioni.")]; return; }
  void (^cb)(NSString *, NSArray *) = self.completion;
  [self dismissViewControllerAnimated:YES completion:^{ if (cb) cb(q, o); }];
}
@end

// ---- Video fallback viewer ----------------------------------------------------------------------------------------------------
// Some clips (mostly GIFs: short mp4 files without a sound track) are refused by the movie player of old iOS versions. This viewer tries
// AVPlayer first (it says why it fails) and, if that fails too, decodes a few frames with AVAssetImageGenerator and loops them.
static NSString *WAErrCode(NSError *e) {
  if (!e) return @"?";
  NSError *u = [[e userInfo] objectForKey:NSUnderlyingErrorKey];
  return [NSString stringWithFormat:@"%@ %ld%@", [e domain], (long)[e code], u ? [NSString stringWithFormat:@" / %ld", (long)[u code]] : @""];
}
static NSString *WAFour(const uint8_t *p) {
  char c[5]; int j; for (j = 0; j < 4; j++) c[j] = (p[j] >= 32 && p[j] < 127) ? (char)p[j] : '?'; c[4] = 0;
  return [NSString stringWithUTF8String:c];
}
// Top-level boxes of an mp4 file ("ftyp moov mdat"): a "moof" box means a fragmented file, which old iOS versions cannot play.
static NSString *WAMp4Boxes(NSData *d) {
  NSMutableString *s = [NSMutableString string];
  const uint8_t *p = [d bytes]; unsigned long long n = [d length], pos = 0; int k = 0;
  while (pos + 8 <= n && k < 10) {
    unsigned long long sz = ((unsigned long long)p[pos] << 24) | ((unsigned long long)p[pos + 1] << 16) | ((unsigned long long)p[pos + 2] << 8) | p[pos + 3];
    [s appendFormat:@"%@ ", WAFour(p + pos + 4)];
    if (sz == 1 && pos + 16 <= n) { int j; sz = 0; for (j = 0; j < 8; j++) sz = (sz << 8) | p[pos + 8 + j]; }
    if (sz < 8) break;
    pos += sz; k++;
  }
  return s;
}
static NSString *WATrackInfo(AVURLAsset *as) {
  NSArray *vt = [as tracksWithMediaType:AVMediaTypeVideo];
  if (![vt count]) return @"nessuna traccia video";
  AVAssetTrack *t = [vt objectAtIndex:0];
  NSString *cc = @"?"; NSArray *fd = t.formatDescriptions;
  if ([fd count]) { uint32_t st = (uint32_t)CMFormatDescriptionGetMediaSubType((__bridge CMFormatDescriptionRef)[fd objectAtIndex:0]); uint8_t b[4] = { (uint8_t)(st >> 24), (uint8_t)(st >> 16), (uint8_t)(st >> 8), (uint8_t)st }; cc = WAFour(b); }
  CGSize sz = t.naturalSize;
  return [NSString stringWithFormat:@"%d tracce video, codec %@, %.0fx%.0f, %.0f fps, %.0f kbps", (int)[vt count], cc, sz.width, sz.height, t.nominalFrameRate, t.estimatedDataRate / 1000.0];
}

@interface WAVideoFallbackViewController : UIViewController
@property (nonatomic, copy) void (^onClose)(void);
- (id)initWithPath:(NSString *)path loop:(BOOL)loop;
@end

@implementation WAVideoFallbackViewController {
  NSString *_path; BOOL _loop;
  AVPlayer *_player; AVPlayerItem *_item; AVPlayerLayer *_layer;
  UIImageView *_iv; UILabel *_msg; UIActivityIndicatorView *_spin; UIButton *_closeBtn;
  AVAssetImageGenerator *_gen; NSTimer *_wd;
  BOOL _obs, _framesStarted, _playing, _closed; id _endTok;
}
- (id)initWithPath:(NSString *)path loop:(BOOL)loop {
  self = [super init];
  if (self) { _path = [path copy]; _loop = loop; self.modalTransitionStyle = UIModalTransitionStyleCrossDissolve; }
  return self;
}
- (BOOL)shouldAutorotate { return YES; }
- (NSUInteger)supportedInterfaceOrientations { return UIInterfaceOrientationMaskAll; }
- (BOOL)shouldAutorotateToInterfaceOrientation:(UIInterfaceOrientation)o { return YES; }
- (void)viewDidLoad {
  [super viewDidLoad];
  self.view.backgroundColor = [UIColor blackColor];
  CGRect b = self.view.bounds;
  _iv = [[UIImageView alloc] initWithFrame:b]; _iv.contentMode = UIViewContentModeScaleAspectFit; _iv.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
  [self.view addSubview:_iv];
  _msg = [[UILabel alloc] initWithFrame:CGRectInset(b, 24, 80)]; _msg.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
  _msg.backgroundColor = [UIColor clearColor]; _msg.textColor = [UIColor whiteColor]; _msg.textAlignment = NSTextAlignmentCenter; _msg.numberOfLines = 0; _msg.font = [UIFont systemFontOfSize:15]; _msg.hidden = YES;
  [self.view addSubview:_msg];
  _spin = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhiteLarge];
  _spin.center = CGPointMake(b.size.width / 2, b.size.height / 2); _spin.autoresizingMask = UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleBottomMargin | UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
  [self.view addSubview:_spin]; [_spin startAnimating];
  _closeBtn = [UIButton buttonWithType:UIButtonTypeCustom]; _closeBtn.frame = CGRectMake(8, 26, 44, 44);
  [_closeBtn setTitle:@"\u2715" forState:UIControlStateNormal]; _closeBtn.titleLabel.font = [UIFont boldSystemFontOfSize:24];
  [_closeBtn setTitleColor:[UIColor colorWithWhite:1 alpha:0.85] forState:UIControlStateNormal];
  [_closeBtn addTarget:self action:@selector(close) forControlEvents:UIControlEventTouchUpInside];
  [self.view addSubview:_closeBtn];
  UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(close)]; [self.view addGestureRecognizer:tap];
  [self startPlayer];
}
- (void)viewDidLayoutSubviews { [super viewDidLayoutSubviews]; _layer.frame = self.view.bounds; }

- (void)startPlayer {
  _item = [AVPlayerItem playerItemWithURL:[NSURL fileURLWithPath:_path]];
  [_item addObserver:self forKeyPath:@"status" options:NSKeyValueObservingOptionNew context:NULL]; _obs = YES;
  _player = [AVPlayer playerWithPlayerItem:_item];
  _layer = [AVPlayerLayer playerLayerWithPlayer:_player]; _layer.frame = self.view.bounds; _layer.videoGravity = AVLayerVideoGravityResizeAspect;
  [self.view.layer insertSublayer:_layer atIndex:0];
  __weak WAVideoFallbackViewController *ws = self;
  if (_loop) _endTok = [[NSNotificationCenter defaultCenter] addObserverForName:AVPlayerItemDidPlayToEndTimeNotification object:_item queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
    WAVideoFallbackViewController *s = ws; if (!s || !s->_player) return;
    [s->_player seekToTime:kCMTimeZero]; [s->_player play];
  }];
  [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(itemFailed:) name:AVPlayerItemFailedToPlayToEndTimeNotification object:_item];
  [_player play];
  _wd = [NSTimer scheduledTimerWithTimeInterval:3.0 target:self selector:@selector(watchdog) userInfo:nil repeats:NO];
}
- (void)observeValueForKeyPath:(NSString *)kp ofObject:(id)o change:(NSDictionary *)c context:(void *)ctx {
  dispatch_async(dispatch_get_main_queue(), ^{
    if (_closed || _framesStarted || o != _item) return;
    if (_item.status == AVPlayerItemStatusReadyToPlay) { _playing = YES; [_spin stopAnimating]; [WAPairing appendLog:@"video: lettore alternativo (AVPlayer) in riproduzione"]; }
    else if (_item.status == AVPlayerItemStatusFailed) { [WAPairing appendLog:[NSString stringWithFormat:@"video: AVPlayer fallito (%@): %@", WAErrCode(_item.error), [_item.error localizedDescription]]]; [self startFrames]; }
  });
}
- (void)itemFailed:(NSNotification *)n {
  NSError *e = [[n userInfo] objectForKey:AVPlayerItemFailedToPlayToEndTimeErrorKey];
  [WAPairing appendLog:[NSString stringWithFormat:@"video: AVPlayer si \u00e8 fermato (%@)", WAErrCode(e)]];
  [self startFrames];
}
- (void)watchdog {
  _wd = nil;
  if (!_playing && !_framesStarted && !_closed) { [WAPairing appendLog:@"video: AVPlayer non parte entro 3 s, provo i frame"]; [self startFrames]; }
}
- (void)stopPlayer {
  if (_endTok) { [[NSNotificationCenter defaultCenter] removeObserver:_endTok]; _endTok = nil; }
  if (_item) [[NSNotificationCenter defaultCenter] removeObserver:self name:AVPlayerItemFailedToPlayToEndTimeNotification object:_item];
  if (_obs) { [_item removeObserver:self forKeyPath:@"status"]; _obs = NO; }
  [_player pause]; [_layer removeFromSuperlayer]; _layer = nil; _player = nil; _item = nil;
}
- (void)fail:(NSString *)why {
  [WAPairing appendLog:[@"video: nessun metodo ha funzionato: " stringByAppendingString:why]];
  [_spin stopAnimating]; _msg.text = [NSString stringWithFormat:@"%@\n\n%@", WAT(@"Impossibile riprodurre questo video: guarda il Connection log."), why]; _msg.hidden = NO;
}
// Last resort: decode up to 36 frames of the clip (memory capped at about 9 MB) and loop them as an animation.
- (void)startFrames {
  if (_framesStarted || _closed) return;
  _framesStarted = YES; [_wd invalidate]; _wd = nil; [self stopPlayer];
  AVURLAsset *as = [AVURLAsset URLAssetWithURL:[NSURL fileURLWithPath:_path] options:nil];
  double secs = CMTimeGetSeconds(as.duration); if (!(secs > 0.2)) secs = 3; if (secs > 8) secs = 8;
  NSArray *vt = [as tracksWithMediaType:AVMediaTypeVideo];
  if (![vt count]) { [self fail:@"nessuna traccia video"]; return; }
  CGSize ns = ((AVAssetTrack *)[vt objectAtIndex:0]).naturalSize; if (ns.width < 2 || ns.height < 2) ns = CGSizeMake(320, 240);
  int n = (int)MIN(36.0, MAX(6.0, secs * 10.0));
  double sc = MIN(1.0, sqrt((9.0e6 / 4.0 / n) / (ns.width * ns.height)));
  _gen = [[AVAssetImageGenerator alloc] initWithAsset:as];
  _gen.appliesPreferredTrackTransform = YES; _gen.maximumSize = CGSizeMake(floor(ns.width * sc), floor(ns.height * sc));
  _gen.requestedTimeToleranceBefore = kCMTimeZero; _gen.requestedTimeToleranceAfter = kCMTimeZero;
  NSMutableArray *times = [NSMutableArray array], *got = [NSMutableArray array]; int i;
  for (i = 0; i < n; i++) { [times addObject:[NSValue valueWithCMTime:CMTimeMakeWithSeconds(secs * i / n, 600)]]; [got addObject:[NSNull null]]; }
  double step = secs / n; __block int done = 0; __block NSString *lastErr = nil;
  [WAPairing appendLog:[NSString stringWithFormat:@"video: provo %d frame (%.0fx%.0f)", n, ns.width * sc, ns.height * sc]];
  [_gen generateCGImagesAsynchronouslyForTimes:times completionHandler:^(CMTime rt, CGImageRef im, CMTime at, AVAssetImageGeneratorResult res, NSError *err) {
    UIImage *ui = (res == AVAssetImageGeneratorSucceeded && im) ? [UIImage imageWithCGImage:im] : nil;
    int idx = (int)floor(CMTimeGetSeconds(rt) / step + 0.5);
    NSString *es = (res == AVAssetImageGeneratorFailed && err) ? WAErrCode(err) : nil;
    dispatch_async(dispatch_get_main_queue(), ^{
      if (_closed) return;
      if (ui && idx >= 0 && idx < n) [got replaceObjectAtIndex:idx withObject:ui];
      if (es) lastErr = es;
      if (++done < n) return;
      NSMutableArray *fr = [NSMutableArray array]; for (id o in got) if ([o isKindOfClass:[UIImage class]]) [fr addObject:o];
      _gen = nil;
      if (![fr count]) { [self fail:[NSString stringWithFormat:@"frame: %@", lastErr ? lastErr : @"nessun frame"]]; return; }
      [WAPairing appendLog:[NSString stringWithFormat:@"video: %d frame su %d decodificati, animazione avviata", (int)[fr count], n]];
      [_spin stopAnimating]; _iv.animationImages = fr; _iv.animationDuration = secs; _iv.animationRepeatCount = _loop ? 0 : 1; [_iv startAnimating];
    });
  }];
}
- (void)close {
  if (_closed) return; _closed = YES;
  [_wd invalidate]; _wd = nil; [_gen cancelAllCGImageGeneration]; _gen = nil; [self stopPlayer]; [_iv stopAnimating];
  void (^cb)(void) = self.onClose; self.onClose = nil;
  [self dismissViewControllerAnimated:YES completion:^{ if (cb) cb(); }];
}
- (void)dealloc { [_wd invalidate]; [self stopPlayer]; }
@end

// Plays a received video. GIFs arrive as short mp4 files without a sound track: they open in the fallback viewer and loop. Other videos use
// the movie player and, if it refuses the file, the same fallback viewer. The log gets the size, the box layout, the codec and the reason
// of every failure, so a damaged download can be told from a codec the phone lacks. `done` runs when the video was watched (view once).
static void WAPlayVideo(UIViewController *host, NSString *path, void (^done)(void)) {
  NSData *d = [NSData dataWithContentsOfFile:path options:NSDataReadingMappedIfSafe error:NULL];
  NSString *tp = @"?", *br = @"?"; if ([d length] >= 12) { tp = WAFour((const uint8_t *)[d bytes] + 4); br = WAFour((const uint8_t *)[d bytes] + 8); }
  AVURLAsset *as = [AVURLAsset URLAssetWithURL:[NSURL fileURLWithPath:path] options:nil];
  BOOL noAudio = [[as tracksWithMediaType:AVMediaTypeAudio] count] == 0;
  double secs = CMTimeGetSeconds(as.duration); if (secs != secs || secs < 0) secs = 0;
  BOOL gif = noAudio && secs > 0 && secs < 20;
  [WAPairing appendLog:[NSString stringWithFormat:@"video: %lu byte, tipo '%@' marca '%@', box [%@], %.1f s, %@, %@", (unsigned long)[d length], tp, br, WAMp4Boxes(d), secs, noAudio ? @"senza audio (GIF?)" : @"con audio", [path lastPathComponent]]];
  [WAPairing appendLog:[NSString stringWithFormat:@"video: %@, riproducibile per iOS: %@", WATrackInfo(as), as.playable ? @"s\u00ec" : @"no"]];
  void (^viaFallback)(void) = ^{
    WAVideoFallbackViewController *fv = [[WAVideoFallbackViewController alloc] initWithPath:path loop:gif];
    fv.onClose = done;
    [host presentViewController:fv animated:YES completion:nil];
  };
  if (gif) { viaFallback(); return; }
  MPMoviePlayerViewController *mv = [[MPMoviePlayerViewController alloc] initWithContentURL:[NSURL fileURLWithPath:path]];
  __block id tok = [[NSNotificationCenter defaultCenter] addObserverForName:MPMoviePlayerPlaybackDidFinishNotification object:mv.moviePlayer queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
    int why = [[[n userInfo] objectForKey:MPMoviePlayerPlaybackDidFinishReasonUserInfoKey] intValue];
    [[NSNotificationCenter defaultCenter] removeObserver:tok]; tok = nil;
    if (why == MPMovieFinishReasonPlaybackError) {
      NSError *me = [[n userInfo] objectForKey:@"error"];
      [WAPairing appendLog:[NSString stringWithFormat:@"video: riproduzione fallita (%@) %@, provo il lettore alternativo", [path lastPathComponent], me ? WAErrCode(me) : @""]];
      [host dismissMoviePlayerViewControllerAnimated];
      dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.7 * NSEC_PER_SEC)), dispatch_get_main_queue(), viaFallback);
    } else if (done) done();
  }];
  [host presentMoviePlayerViewControllerAnimated:mv];
}

// A short clip without a sound track and under 3 MB is a GIF even when the sender did not mark it (messages received before the flag was read).
static BOOL WALooksLikeGif(NSString *path) {
  NSDictionary *at = [[NSFileManager defaultManager] attributesOfItemAtPath:path error:NULL];
  if ([[at objectForKey:NSFileSize] unsignedLongLongValue] > 3ULL * 1024 * 1024) return NO;
  AVURLAsset *as = [AVURLAsset URLAssetWithURL:[NSURL fileURLWithPath:path] options:nil];
  double secs = CMTimeGetSeconds(as.duration);
  return secs > 0 && secs < 15 && [[as tracksWithMediaType:AVMediaTypeVideo] count] > 0 && [[as tracksWithMediaType:AVMediaTypeAudio] count] == 0;
}

@implementation ChatViewController {
  NSUInteger _winLimit, _winLastN; BOOL _winLoading;          // only the newest messages are laid out at first: opening a long chat was slow
  UIImageView *_wpView;
  WAMessage *_editTarget; UIView *_searchBox; UISearchBar *_sbar; NSArray *_hits; NSInteger _hitPos;
  WAMessage *_dlMsg;                                        // document whose download sheet is open
  UIDocumentInteractionController *_dic;                    // keeps the document preview / "Open in..." controller alive
  WAChat *_chat;
  UITableView *_table;
  NSArray *_items;             // messages interleaved with transient date-separator rows
  UIView *_bar, *_replyBar, *_unknownBar, *_blockBar;
  BOOL _selMode; NSMutableArray *_sel; UIToolbar *_selBar; UILabel *_selCount;   // multi-select mode
  NSMutableArray *_saveQueue; NSInteger _saveTotal, _saveFail;                    // batch save to the gallery
  UIButton *_emojiBtn;
  WAEmojiPanel *_emojiPanel;
  WAEmojiPanel *_reactPanel; UIControl *_reactDim;          // emoji picker opened by "+" on the reactions bar
  BOOL _emojiOn;
  UILabel *_replyName, *_replyText, *_unknownLabel;
  UITextField *_field;
  UIButton *_micBtn, *_sendBtn, *_attachBtn, *_saveBtn, *_blockBtn;
  UIPopoverController *_pop;
  AVAudioRecorder *_rec;
  NSString *_recPath;
  NSDate *_recStart;
  CLLocationManager *_loc;
  UIControl *_overlay;
  UIView *_popup;
  WAMessage *_target;          // message the reaction popup / action menu refers to
  NSArray *_links;
  CGPoint _lastTap;            // last tap inside the table (to know which album tile was hit)
  NSMutableDictionary *_albums;   // first message pointer -> album bubble, so the same group keeps the same object
  WAMessage *_replyTo;         // message being quoted by the next send
  WAMessage *_savingCard;      // contact card whose number is being saved
  CGFloat _lastTableW, _kbOver;
  BOOL _inTyping, _unknownShown, _unknownChecked;
  // header
  UIView *_titleBox;
  UILabel *_nameLabel, *_statusLabel;
  UIButton *_avatarBtn;
  NSTimer *_statusTimer;
}

- (id)initWithChat:(WAChat *)chat {
  self = [super init];
  if (self) { _chat = chat; self.hidesBottomBarWhenPushed = YES; self.title = chat.name; }
  return self;
}

#pragma mark - items (messages + date separators)

static BOOL SameDay(NSDate *a, NSDate *b) {
  NSCalendar *cal = [NSCalendar currentCalendar];
  unsigned u = NSYearCalendarUnit | NSMonthCalendarUnit | NSDayCalendarUnit;
  NSDateComponents *x = [cal components:u fromDate:a], *y = [cal components:u fromDate:b];
  return x.year == y.year && x.month == y.month && x.day == y.day;
}

static BOOL SameItem(WAMessage *a, WAMessage *b) {
  if (a.kind == WAKindDate && b.kind == WAKindDate) return [a.text isEqualToString:b.text];
  if (a.kind == WAKindAlbum && b.kind == WAKindAlbum) return [a.albumItems count] == [b.albumItems count] && [a.albumItems objectAtIndex:0] == [b.albumItems objectAtIndex:0];
  return a == b;
}

// Photos/videos that are not captions or stickers can be grouped into one album bubble.
static BOOL AlbumPiece(WAMessage *m) { return m.kind == WAKindImage && !m.sticker && m.image; }
static BOOL SameRun(WAMessage *a, WAMessage *b) {
  if (!AlbumPiece(a) || !AlbumPiece(b) || a.outgoing != b.outgoing) return NO;
  if (!a.outgoing && ((a.senderPhone || b.senderPhone) && ![a.senderPhone isEqual:b.senderPhone])) return NO;
  return a.date && b.date && fabs([b.date timeIntervalSinceDate:a.date]) < 120;
}

- (void)rebuildItems {
  NSMutableArray *a = [NSMutableArray array];
  NSDate *prev = nil;
  if (!_albums) _albums = [NSMutableDictionary dictionary];
  NSArray *msgs = [_chat.messages copy]; NSUInteger n = [msgs count], i = 0;
  if (!_winLimit) _winLimit = 50;
  else if (n > _winLastN && _winLastN) _winLimit += n - _winLastN;      // new messages must not push older ones out of the window
  _winLastN = n;
  if (n > _winLimit) { msgs = [msgs subarrayWithRange:NSMakeRange(n - _winLimit, _winLimit)]; n = _winLimit; }
  NSMutableSet *used = [NSMutableSet set];
  while (i < n) {
    WAMessage *m = [msgs objectAtIndex:i];
    NSDate *d = m.date ? m.date : [NSDate date];
    if (!prev || !SameDay(prev, d)) [a addObject:[WAMessage dateSeparator:d]];
    if (!m.outgoing && !m.senderPhone && !_chat.isGroup && [_chat.phone length] && m.kind == WAKindAudio) m.senderPhone = _chat.phone;   // thumbnail of the voice note
    if (AlbumPiece(m)) {
      NSUInteger j = i + 1;
      while (j < n && SameRun([msgs objectAtIndex:j - 1], [msgs objectAtIndex:j])) j++;
      if (j - i >= 4) {
        NSArray *run = [msgs subarrayWithRange:NSMakeRange(i, j - i)];
        NSString *key = [NSString stringWithFormat:@"%p", m];
        WAMessage *al = [_albums objectForKey:key];
        if (!al) { al = [[WAMessage alloc] init]; al.kind = WAKindAlbum; [_albums setObject:al forKey:key]; }
        WAMessage *last = [run lastObject];
        al.albumItems = run; al.outgoing = m.outgoing; al.date = last.date; al.state = last.state; al.msgId = m.msgId;
        al.showSender = m.showSender; al.senderName = m.senderName; al.senderPhone = m.senderPhone;
        [used addObject:key]; [a addObject:al]; prev = last.date ? last.date : d; i = j; continue;
      }
    }
    [a addObject:m]; prev = d; i++;
  }
  for (NSString *k in [_albums allKeys]) if (![used containsObject:k]) [_albums removeObjectForKey:k];
  _items = a;
}

- (WAMessage *)itemAtRow:(NSInteger)row {
  if (row < 0 || (NSUInteger)row >= [_items count]) return nil;
  return [_items objectAtIndex:row];
}

#pragma mark - view setup

- (UIButton *)navButton:(int)icon action:(SEL)sel {
  UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
  b.frame = CGRectMake(0, 0, 30, 28);
  [b setImage:[WAUI navIcon:icon] forState:UIControlStateNormal];
  b.imageView.contentMode = UIViewContentModeScaleAspectFit;
  b.showsTouchWhenHighlighted = YES;
  [b addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];
  return b;
}

- (void)viewDidLoad {
  [super viewDidLoad];
  CGRect b = self.view.bounds;
  self.view.backgroundColor = [WAUI chatWallpaper];         // fixed wallpaper behind the scrolling bubbles
  _wpView = [[UIImageView alloc] initWithFrame:b];          // optional per-chat custom wallpaper on top of the default one
  _wpView.contentMode = UIViewContentModeScaleAspectFill; _wpView.clipsToBounds = YES; _wpView.hidden = YES;
  _wpView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
  [self.view addSubview:_wpView];
  [self rebuildItems];

  _table = [[UITableView alloc] initWithFrame:CGRectMake(0, 0, b.size.width, b.size.height - kBarH) style:UITableViewStylePlain];
  _table.backgroundColor = [UIColor clearColor];
  _table.opaque = NO;
  _table.separatorStyle = UITableViewCellSeparatorStyleNone;
  _table.contentInset = UIEdgeInsetsMake(6, 0, 8, 0);       // last bubble never touches the input bar
  _table.dataSource = self; _table.delegate = self;
  [self.view addSubview:_table];

  UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(longPress:)];
  lp.minimumPressDuration = 0.45;
  [_table addGestureRecognizer:lp];
  UIPanGestureRecognizer *sw = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(swipeReply:)];
  sw.delegate = self; [_table addGestureRecognizer:sw];
  UITapGestureRecognizer *dt = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(doubleTap:)];
  dt.numberOfTapsRequired = 2; dt.cancelsTouchesInView = NO;
  [_table addGestureRecognizer:dt];
  UITapGestureRecognizer *spy = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(tapSpy:)];
  spy.cancelsTouchesInView = NO; [_table addGestureRecognizer:spy];

  [self buildUnknownBar];
  [self buildReplyBar];
  [self buildBar];
  [self buildHeader];

  NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
  [nc addObserver:self selector:@selector(storeChanged:) name:WAStoreChanged object:nil];
  [nc addObserver:self selector:@selector(typingChanged:) name:WATypingChanged object:nil];
  [nc addObserver:self selector:@selector(storeChanged:) name:@"WALinkPreviewReady" object:nil];
  [nc addObserver:self selector:@selector(themeChanged) name:@"WAThemeChanged" object:nil];
  [nc addObserver:self selector:@selector(kb:) name:UIKeyboardWillShowNotification object:nil];
  [nc addObserver:self selector:@selector(kb:) name:UIKeyboardWillHideNotification object:nil];
  [self layoutChat];
}

- (void)dealloc {
  [_statusTimer invalidate];
  _pop.delegate = nil;
  [[NSNotificationCenter defaultCenter] removeObserver:self];
}

// Input bar: [round attach button] [pill text field] [mic | send]
- (void)buildBar {
  CGFloat w = self.view.bounds.size.width;
  _bar = [[UIView alloc] initWithFrame:CGRectMake(0, self.view.bounds.size.height - kBarH, w, kBarH)];
  _bar.backgroundColor = [WAUI flatTheme] ? [WAUI flatBar] : WA_RGB(212, 217, 225);
  { UIImageView *bg = [[UIImageView alloc] initWithImage:[WAUI inputBarBackground]]; bg.frame = _bar.bounds; bg.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight; [_bar addSubview:bg]; }

  _attachBtn = [UIButton buttonWithType:UIButtonTypeCustom];
  _attachBtn.frame = CGRectMake(4, 6, 32, 32);
  [_attachBtn setImage:[WAUI attachButtonImage] forState:UIControlStateNormal];
  [_attachBtn addTarget:self action:@selector(attach) forControlEvents:UIControlEventTouchUpInside];
  [_bar addSubview:_attachBtn];

  _field = [[UITextField alloc] initWithFrame:CGRectMake(78, 7, w - 78 - 60, 30)];   // ends 94pt before the right edge: clear of sticker / mic / send
  _field.autoresizingMask = UIViewAutoresizingFlexibleWidth;
  _field.borderStyle = UITextBorderStyleNone;
  _field.background = [WAUI pillImage];
  _field.placeholder = WAT(@"Message");
  _field.font = [UIFont systemFontOfSize:[WAUI fs:16]];
  _field.delegate = self; _field.returnKeyType = UIReturnKeySend;
  if ([WAUI flatTheme]) { _field.textColor = [WAUI flatText]; _field.keyboardAppearance = [WAUI darkTheme] ? UIKeyboardAppearanceAlert : UIKeyboardAppearanceDefault; }
  _field.contentVerticalAlignment = UIControlContentVerticalAlignmentCenter;
  _field.leftView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 12, 30)]; _field.leftViewMode = UITextFieldViewModeAlways;
  _emojiBtn = [UIButton buttonWithType:UIButtonTypeCustom];
  _emojiBtn.frame = CGRectMake(0, 0, 30, 30);
  [_emojiBtn setImage:[WAIcons emojiButton:NO] forState:UIControlStateNormal];
  [_emojiBtn addTarget:self action:@selector(toggleEmoji) forControlEvents:UIControlEventTouchUpInside];
  _field.rightView = _emojiBtn; _field.rightViewMode = UITextFieldViewModeAlways;
  [_field addTarget:self action:@selector(fieldChanged) forControlEvents:UIControlEventEditingChanged];
  [_bar addSubview:_field];

  UIButton *stk = [UIButton buttonWithType:UIButtonTypeCustom];
  stk.frame = CGRectMake(40, 6, 32, 32);
  [stk setImage:[WAUI stickerButtonImage] forState:UIControlStateNormal];
  [stk addTarget:self action:@selector(pickSticker) forControlEvents:UIControlEventTouchUpInside];
  [_bar addSubview:stk];

  _micBtn = [UIButton buttonWithType:UIButtonTypeCustom];
  _micBtn.frame = CGRectMake(w - 46, 6, 36, 32);
  _micBtn.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
  [_micBtn setBackgroundImage:[WAUI greyButtonImage] forState:UIControlStateNormal];
  [_micBtn setImage:[WAUI micImageActive:NO] forState:UIControlStateNormal];
  [_micBtn addTarget:self action:@selector(micTap) forControlEvents:UIControlEventTouchUpInside];
  { UILongPressGestureRecognizer *mlp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(micHold:)]; mlp.minimumPressDuration = 0.25; [_micBtn addGestureRecognizer:mlp]; }
  [_bar addSubview:_micBtn];

  _sendBtn = [UIButton buttonWithType:UIButtonTypeCustom];
  _sendBtn.frame = CGRectMake(w - 50, 7, 44, 30);   // 6pt right margin, 6pt gap to the text field
  _sendBtn.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
  [_sendBtn setImage:[WAUI sendButtonImage] forState:UIControlStateNormal];
  [_sendBtn addTarget:self action:@selector(sendText) forControlEvents:UIControlEventTouchUpInside];
  _sendBtn.hidden = YES;
  [_bar addSubview:_sendBtn];
  [self.view addSubview:_bar];
  [self buildBlockBar];
}

- (void)buildReplyBar {
  _replyBar = [[UIView alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, kReplyH)];
  _replyBar.backgroundColor = [WAUI flatTheme] ? [WAUI flatBar] : WA_RGB(232, 236, 241);
  _replyBar.clipsToBounds = YES;
  _replyBar.hidden = YES;
  UIView *stripe = [[UIView alloc] initWithFrame:CGRectMake(8, 6, 3, kReplyH - 12)];
  stripe.backgroundColor = WA_RGB(62, 172, 70);
  [_replyBar addSubview:stripe];
  _replyName = [[UILabel alloc] initWithFrame:CGRectMake(18, 5, self.view.bounds.size.width - 70, 16)];
  _replyName.autoresizingMask = UIViewAutoresizingFlexibleWidth;
  _replyName.font = [UIFont boldSystemFontOfSize:13]; _replyName.textColor = WA_RGB(56, 130, 60); _replyName.backgroundColor = [UIColor clearColor];
  [_replyBar addSubview:_replyName];
  _replyText = [[UILabel alloc] initWithFrame:CGRectMake(18, 22, self.view.bounds.size.width - 70, 16)];
  _replyText.autoresizingMask = UIViewAutoresizingFlexibleWidth;
  _replyText.font = [UIFont systemFontOfSize:13]; _replyText.textColor = [UIColor grayColor]; _replyText.backgroundColor = [UIColor clearColor];
  _replyText.lineBreakMode = NSLineBreakByTruncatingTail;
  [_replyBar addSubview:_replyText];
  UIButton *x = [UIButton buttonWithType:UIButtonTypeCustom];
  x.frame = CGRectMake(self.view.bounds.size.width - 44, 0, 44, kReplyH);
  x.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
  x.titleLabel.font = [UIFont boldSystemFontOfSize:18];
  [x setTitle:@"✕" forState:UIControlStateNormal];
  [x setTitleColor:[UIColor grayColor] forState:UIControlStateNormal];
  [x addTarget:self action:@selector(cancelReply) forControlEvents:UIControlEventTouchUpInside];
  [_replyBar addSubview:x];
  [self.view addSubview:_replyBar];
}

// Top bar for numbers that are not in the address book: [message] [Save] [Block]
- (void)buildUnknownBar {
  CGFloat w = self.view.bounds.size.width;
  _unknownBar = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, kUnknownH)];
  _unknownBar.backgroundColor = [WAUI flatTheme] ? [WAUI flatBar] : WA_RGB(236, 239, 244);
  _unknownBar.clipsToBounds = YES;
  _unknownBar.hidden = YES;
  _unknownBar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
  UIView *line = [[UIView alloc] initWithFrame:CGRectMake(0, kUnknownH - 1, w, 1)];
  line.backgroundColor = [WAUI flatTheme] ? [WAUI flatLine] : WA_RGB(176, 182, 192);
  line.autoresizingMask = UIViewAutoresizingFlexibleWidth;
  [_unknownBar addSubview:line];
  _blockBtn = [WAUI glossyButton:WAT(@"Block") top:WA_RGB(236, 110, 98) bottom:WA_RGB(190, 40, 30) border:WA_RGB(130, 30, 24) frame:CGRectMake(w - 74, 8, 66, 30)];
  _blockBtn.titleLabel.font = [UIFont boldSystemFontOfSize:14];
  _blockBtn.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
  [_blockBtn addTarget:self action:@selector(blockUnknown) forControlEvents:UIControlEventTouchUpInside];
  [_unknownBar addSubview:_blockBtn];
  _saveBtn = [WAUI glossyButton:WAT(@"Save") top:WA_RGB(120, 204, 120) bottom:WA_RGB(48, 144, 56) border:WA_RGB(30, 100, 40) frame:CGRectMake(w - 74 - 6 - 66, 8, 66, 30)];
  _saveBtn.titleLabel.font = [UIFont boldSystemFontOfSize:14];
  _saveBtn.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
  [_saveBtn addTarget:self action:@selector(saveUnknown) forControlEvents:UIControlEventTouchUpInside];
  [_unknownBar addSubview:_saveBtn];
  _unknownLabel = [[UILabel alloc] initWithFrame:CGRectMake(10, 4, w - 74 - 6 - 66 - 20, 38)];
  _unknownLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
  _unknownLabel.numberOfLines = 2; _unknownLabel.font = [UIFont systemFontOfSize:12];
  _unknownLabel.textColor = WA_RGB(70, 76, 88); _unknownLabel.backgroundColor = [UIColor clearColor];
  _unknownLabel.text = WAT(@"This number is not in your contacts.");
  [_unknownBar addSubview:_unknownLabel];
  [self.view addSubview:_unknownBar];
}

// White magnifier for the navigation bar.
static UIImage *SearchGlyph(void) {
  UIGraphicsBeginImageContextWithOptions(CGSizeMake(28, 28), NO, 0);
  CGContextRef c = UIGraphicsGetCurrentContext();
  BOOL fl = [WAUI flatTheme];
  if (!fl) CGContextSetShadowWithColor(c, CGSizeMake(0, -1), 1, [[UIColor colorWithWhite:0 alpha:0.5] CGColor]);
  CGContextSetStrokeColorWithColor(c, [(fl ? [WAUI flatBlue] : [UIColor whiteColor]) CGColor]); CGContextSetLineWidth(c, fl ? 2.0f : 2.6f); CGContextSetLineCap(c, kCGLineCapRound);
  CGContextStrokeEllipseInRect(c, CGRectMake(5, 5, 13, 13));
  CGContextMoveToPoint(c, 16.5f, 16.5f); CGContextAddLineToPoint(c, 23, 23); CGContextStrokePath(c);
  UIImage *im = UIGraphicsGetImageFromCurrentImageContext(); UIGraphicsEndImageContext();
  return im;
}

// Header: [< Chats]   name / online-last seen   [video] [call] [picture]
// The three right-hand controls live in ONE fixed-size container item, so the navigation bar can never mis-place them
// (they used to jump to the left edge) and the centered title only has to avoid one known width.
- (void)buildHeader {
  _titleBox = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 100, 36)];
  _nameLabel = [[UILabel alloc] init];
  _nameLabel.font = [UIFont boldSystemFontOfSize:16]; _nameLabel.textColor = [WAUI flatTheme] ? [WAUI flatText] : [UIColor whiteColor];
  _nameLabel.backgroundColor = [UIColor clearColor]; _nameLabel.textAlignment = NSTextAlignmentCenter;
  _nameLabel.shadowColor = [UIColor colorWithRed:0 green:0 blue:0 alpha:0.5]; _nameLabel.shadowOffset = CGSizeMake(0, -1);
  _nameLabel.lineBreakMode = NSLineBreakByTruncatingTail;
  _nameLabel.adjustsFontSizeToFitWidth = YES; _nameLabel.minimumScaleFactor = 0.75f;
  _statusLabel = [[UILabel alloc] init]; _statusLabel.adjustsFontSizeToFitWidth = YES; _statusLabel.minimumFontSize = 8;
  _statusLabel.font = [UIFont systemFontOfSize:11]; _statusLabel.textColor = [WAUI flatTheme] ? WA_RGB(142, 142, 147) : WA_RGB(222, 232, 245);
  _statusLabel.backgroundColor = [UIColor clearColor]; _statusLabel.textAlignment = NSTextAlignmentCenter;
  _statusLabel.lineBreakMode = NSLineBreakByTruncatingTail;
  [_titleBox addSubview:_nameLabel]; [_titleBox addSubview:_statusLabel];
  UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(showInfo)];
  [_titleBox addGestureRecognizer:tap];
  self.navigationItem.titleView = _titleBox;

  UIView *rg = [[UIView alloc] initWithFrame:CGRectMake(0, 0, kRightW, 30)];
  rg.backgroundColor = [UIColor clearColor];
  UIButton *srch = [UIButton buttonWithType:UIButtonTypeCustom]; srch.frame = CGRectMake(0, 1, 28, 28);
  [srch setImage:SearchGlyph() forState:UIControlStateNormal]; srch.showsTouchWhenHighlighted = YES;
  [srch addTarget:self action:@selector(toggleSearch) forControlEvents:UIControlEventTouchUpInside];
  UIButton *video = [self navButton:1 action:@selector(videoCall)]; video.frame = CGRectMake(31, 1, 28, 28);
  UIButton *voice = [self navButton:0 action:@selector(voiceCall)]; voice.frame = CGRectMake(62, 1, 28, 28);
  _avatarBtn = [UIButton buttonWithType:UIButtonTypeCustom];
  _avatarBtn.frame = CGRectMake(93, 0, 30, 30);
  _avatarBtn.layer.cornerRadius = [WAUI flatTheme] ? 15 : 5; _avatarBtn.clipsToBounds = YES;
  _avatarBtn.layer.borderWidth = [WAUI flatTheme] ? 0 : 1; _avatarBtn.layer.borderColor = [[UIColor colorWithRed:1 green:1 blue:1 alpha:0.7] CGColor];
  [_avatarBtn addTarget:self action:@selector(showInfo) forControlEvents:UIControlEventTouchUpInside];
  [rg addSubview:srch]; [rg addSubview:video]; [rg addSubview:voice]; [rg addSubview:_avatarBtn];
  self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithCustomView:rg];
  if (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad) {                      // iPad: button to show this chat full screen (hides the chat list) and back
    UIButton *fs = [UIButton buttonWithType:UIButtonTypeCustom]; fs.frame = CGRectMake(0, 0, 34, 30); fs.tag = 6601;
    [fs setImage:[self fullScreenIcon:((AppDelegate *)[UIApplication sharedApplication].delegate).fullChat] forState:UIControlStateNormal];
    [fs addTarget:self action:@selector(toggleFull:) forControlEvents:UIControlEventTouchUpInside];
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithCustomView:fs];
  }
  [self updateHeader];
}
- (UIImage *)fullScreenIcon:(BOOL)on {
  UIGraphicsBeginImageContextWithOptions(CGSizeMake(22, 22), NO, 0);
  CGContextRef g = UIGraphicsGetCurrentContext();
  [([WAUI flatTheme] ? [WAUI flatBlue] : [UIColor whiteColor]) setStroke]; CGContextSetLineWidth(g, 2); CGContextSetLineCap(g, kCGLineCapSquare);
  CGFloat a = on ? 8 : 2, b = on ? 14 : 20, l = 6; int i;                       // corner brackets: outward when entering, inward when leaving
  for (i = 0; i < 4; i++) {
    CGFloat x = (i % 2) ? b : a, y = (i / 2) ? b : a, dx = (i % 2) ? -l : l, dy = (i / 2) ? -l : l;
    if (on) { dx = -dx; dy = -dy; }
    CGContextMoveToPoint(g, x + dx, y); CGContextAddLineToPoint(g, x, y); CGContextAddLineToPoint(g, x, y + dy);
  }
  CGContextStrokePath(g);
  UIImage *im = UIGraphicsGetImageFromCurrentImageContext(); UIGraphicsEndImageContext(); return im;
}
- (void)toggleFull:(UIButton *)b {
  AppDelegate *ad = (AppDelegate *)[UIApplication sharedApplication].delegate;
  [ad toggleFullScreenChat];
  [UIView transitionWithView:b duration:0.3 options:UIViewAnimationOptionTransitionCrossDissolve animations:^{ [b setImage:[self fullScreenIcon:ad.fullChat] forState:UIControlStateNormal]; } completion:nil];
  b.transform = CGAffineTransformMakeScale(0.6, 0.6);
  [UIView animateWithDuration:0.15 animations:^{ b.transform = CGAffineTransformMakeScale(1.2, 1.2); } completion:^(BOOL f) { [UIView animateWithDuration:0.15 animations:^{ b.transform = CGAffineTransformIdentity; }]; }];
}

- (NSString *)statusLine {
  if (_inTyping) return @"typing...";
  if (_chat.isGroup) return [_chat.members count] ? [_chat.members componentsJoinedByString:@", "] : WAT(@"Group");
  { NSString *ph = [_chat.phone length] ? _chat.phone : nil;
    NSDictionary *pr = [WAPairing presenceForPhone:ph];
    if (pr) { if ([[pr objectForKey:@"online"] boolValue]) return @"online"; if ([pr objectForKey:@"last"]) return [WAUI lastSeen:[pr objectForKey:@"last"]]; } }
  WAMessage *lastIn = nil;
  for (NSInteger i = [_chat.messages count] - 1; i >= 0; i--) {
    WAMessage *m = [_chat.messages objectAtIndex:i];
    if (!m.outgoing && m.kind != WAKindSystem && m.kind != WAKindDate) { lastIn = m; break; }
  }
  if (!lastIn) return WAT(@"tap here for contact info");
  if ([[NSDate date] timeIntervalSinceDate:lastIn.date] < 120) return @"online";
  return [WAUI lastSeen:lastIn.date];
}

// The title view is centered by UINavigationBar, so it may only use the width that is free on BOTH sides:
// the back button on the left (~88pt incl. margin) and the fixed right container (kRightW + margins).
- (void)updateHeader {
  UINavigationBar *nb = self.navigationController.navigationBar;
  CGFloat navW = nb.bounds.size.width, navH = nb.bounds.size.height;
  if (navW < 1) navW = self.view.bounds.size.width;
  if (navH < 1) navH = 44;
  CGFloat side = MAX(kRightW + 16, 88);
  CGFloat tw = MIN(300, MAX(70, navW - 2 * side));
  CGFloat th = MIN(36, navH - 2);
  { CGRect old = _titleBox.frame;
    if (fabs(old.size.width - tw) > 0.5 || fabs(old.size.height - th) > 0.5 || !self.navigationItem.titleView) {
      _titleBox.frame = CGRectMake(0, 0, tw, th);                 // only on a size change: the bar owns the x position
      self.navigationItem.titleView = nil; self.navigationItem.titleView = _titleBox;
      [nb setNeedsLayout]; [nb layoutIfNeeded];
    } }
  BOOL two = th >= 30;                                       // landscape bar is short: name only
  _nameLabel.frame = CGRectMake(0, two ? 1 : (th - 20) / 2, tw, 20);
  _statusLabel.frame = CGRectMake(0, 20, tw, 14);
  _statusLabel.hidden = !two;
  _nameLabel.text = _chat.name;
  _statusLabel.text = [self statusLine];
  UIImage *av = _chat.groupPhoto ? _chat.groupPhoto : [WAUI avatarForName:_chat.name size:30];
  [_avatarBtn setImage:av forState:UIControlStateNormal];
  _avatarBtn.imageView.contentMode = UIViewContentModeScaleAspectFill;
  self.title = _chat.name;
}

#pragma mark - lifecycle

- (void)themeChanged {                                           // colour / wallpaper changed while this chat is on screen (iPad): update in place
  UIImage *wp = [WASettings chatWallpaperForId:_chat.chatId]; if (!wp) wp = [WAUI defaultChatWallpaper]; _wpView.image = wp; _wpView.hidden = (wp == nil);
  self.view.backgroundColor = [WAUI chatWallpaper];
  self.navigationController.navigationBar.tintColor = [WAUI navTint];
  [UIView transitionWithView:_table duration:0.2 options:UIViewAnimationOptionTransitionCrossDissolve | UIViewAnimationOptionAllowUserInteraction animations:^{ [_table reloadData]; } completion:nil];
}

- (void)viewWillAppear:(BOOL)animated {
  [WAUI setCurrentChat:_chat.chatId];
  [super viewWillAppear:animated];
  [WAStore shared].openChatId = _chat.chatId;
  [[WAStore shared] loadPhotosForChat:_chat];
  { UIImage *wp = [WASettings chatWallpaperForId:_chat.chatId]; if (!wp) wp = [WAUI defaultChatWallpaper]; _wpView.image = wp; _wpView.hidden = (wp == nil); }
  _chat.unread = 0;
  [self rebuildItems];
  [self updateHeader];
  [_statusTimer invalidate];
  _statusTimer = [NSTimer scheduledTimerWithTimeInterval:20 target:self selector:@selector(refreshStatus) userInfo:nil repeats:YES];
  [self layoutChat];
  [_table reloadData];
  [self scrollBottom:NO];
  [self checkUnknownContact];
  [self updateBlockedBar];
  _titleBox.alpha = 0;                                           // hidden until the bar has placed it (no flash over the back button)
  [[NSNotificationCenter defaultCenter] removeObserver:self name:WAPresenceChanged object:nil];
  [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshStatus) name:WAPresenceChanged object:nil];
  if (!_chat.isGroup && [_chat.phone length]) { [[WAPairing live] subscribePresenceOf:_chat.phone]; if (![WAPairing aboutForPhone:_chat.phone]) [[WAPairing live] fetchAboutOf:_chat.phone]; }
}

- (void)viewDidAppear:(BOOL)animated {
  [super viewDidAppear:animated];
  [UIView animateWithDuration:0.15 animations:^{ _titleBox.alpha = 1; }];
  if ([UIApplication sharedApplication].applicationState == UIApplicationStateActive) [[WAPairing live] sendReadForChat:_chat];
}

- (void)refreshStatus { _statusLabel.text = [self statusLine]; }

- (void)viewWillDisappear:(BOOL)animated {
  [super viewWillDisappear:animated];
  if ([[WAStore shared].openChatId isEqualToString:_chat.chatId]) [WAStore shared].openChatId = nil;
  [_statusTimer invalidate]; _statusTimer = nil;
  [[NSNotificationCenter defaultCenter] removeObserver:self name:WAPresenceChanged object:nil];
  [NSObject cancelPreviousPerformRequestsWithTarget:self];
  [self hidePopup];
  [self stopRec:NO];
}

#pragma mark - unknown contact (Save / Block)

- (BOOL)isDismissedUnknown { return [WASettings flag:[@"unkDismiss_" stringByAppendingString:_chat.name ? _chat.name : @""] def:NO]; }

- (void)checkUnknownContact {
  if (_chat.isGroup || ![WAContacts looksLikePhoneNumber:_chat.name] || [WASettings isBlocked:_chat.name] || [self isDismissedUnknown]) {
    [self setUnknownVisible:NO]; return;
  }
  NSString *ident = _chat.name;
  [WAContacts checkSaved:ident completion:^(BOOL saved) {
    ChatViewController *s = self;   // no __weak: it would pull in SjLj unwind symbols on armv7
    if (!s || ![s->_chat.name isEqualToString:ident]) return;
    [s setUnknownVisible:!saved];
  }];
}

- (void)setUnknownVisible:(BOOL)v {
  if (_unknownShown == v) return;
  _unknownShown = v;
  _unknownBar.hidden = !v;
  [UIView animateWithDuration:0.2 animations:^{ [self layoutChat]; }];
}

- (void)saveUnknown {
  _savingCard = nil;
  [self presentNewPersonName:nil phone:_chat.name];
}

- (void)presentNewPersonName:(NSString *)name phone:(NSString *)phone {
  [_field resignFirstResponder];
  if (self.presentedViewController || ![phone length]) return;
  ABRecordRef person = ABPersonCreate();
  if ([name length]) ABRecordSetValue(person, kABPersonFirstNameProperty, (__bridge CFTypeRef)name, NULL);
  ABMutableMultiValueRef mv = ABMultiValueCreateMutable(kABMultiStringPropertyType);
  ABMultiValueAddValueAndLabel(mv, (__bridge CFTypeRef)phone, kABPersonPhoneMobileLabel, NULL);
  ABRecordSetValue(person, kABPersonPhoneProperty, mv, NULL);
  CFRelease(mv);
  ABNewPersonViewController *np = [[ABNewPersonViewController alloc] init];
  np.displayedPerson = person;
  np.newPersonViewDelegate = self;
  CFRelease(person);
  UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:np];
  [self presentViewController:nav animated:YES completion:nil];
}

- (void)newPersonViewController:(ABNewPersonViewController *)vc didCompleteWithNewPerson:(ABRecordRef)person {
  NSString *name = nil;
  if (person) name = (__bridge_transfer NSString *)ABRecordCopyCompositeName(person);
  [self dismissViewControllerAnimated:YES completion:^{
    if (![name length]) { _savingCard = nil; return; }       // cancelled
    if (_savingCard) {                                      // contact card: the button turns into "Scrivi"
      _savingCard.contactSaved = [NSNumber numberWithBool:YES];
      _savingCard = nil;
      [WAContacts load:^(NSArray *c) {}];
      [_table reloadData];
      return;
    }
    _chat.name = name;                                      // the chat now shows the saved contact name
    [WAContacts load:^(NSArray *c) {}];
    [self setUnknownVisible:NO];
    [self updateHeader];
    [[NSNotificationCenter defaultCenter] postNotificationName:WAStoreChanged object:nil];
  }];
}

#pragma mark - blocked contact (Unblock / Clear chat)

// Covers the input bar while the contact is blocked: you cannot write, only unblock or clear the chat.
- (void)buildBlockBar {
  _blockBar = [[UIView alloc] initWithFrame:_bar.bounds];
  _blockBar.backgroundColor = [WAUI flatTheme] ? [WAUI flatBar] : WA_RGB(212, 217, 225); _blockBar.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight; _blockBar.hidden = YES;
  NSArray *tt = [NSArray arrayWithObjects:WAT(@"Sblocca"), WAT(@"Svuota chat"), nil];
  int i;
  for (i = 0; i < 2; i++) {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom]; b.tag = i;
    b.frame = CGRectMake(8 + i * (_bar.bounds.size.width / 2 - 4), 6, _bar.bounds.size.width / 2 - 12, 32);
    b.autoresizingMask = UIViewAutoresizingFlexibleWidth | (i ? UIViewAutoresizingFlexibleLeftMargin : UIViewAutoresizingFlexibleRightMargin);
    [b setTitle:[tt objectAtIndex:i] forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont boldSystemFontOfSize:15]; b.layer.cornerRadius = 7; b.clipsToBounds = YES;
    b.backgroundColor = i ? WA_RGB(196, 62, 52) : WA_RGB(62, 112, 190);
    [b setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [b addTarget:self action:@selector(blockBarTap:) forControlEvents:UIControlEventTouchUpInside];
    [_blockBar addSubview:b];
  }
  [_bar addSubview:_blockBar];
}
- (void)updateBlockedBar {
  BOOL b = [WASettings isChatBlocked:_chat];
  if (_blockBar.hidden != !b) { _blockBar.hidden = !b; if (b) { [_field resignFirstResponder]; [self hidePopup]; } }
}
- (void)blockBarTap:(UIButton *)b {
  if (b.tag == 0) {
    [WASettings setBlocked:NO name:_chat.name phone:_chat.phone];
    [self updateBlockedBar];
  } else {
    UIActionSheet *s = [[UIActionSheet alloc] initWithTitle:WAT(@"Eliminare tutti i messaggi di questa chat?") delegate:self cancelButtonTitle:nil destructiveButtonTitle:WAT(@"Svuota chat") otherButtonTitles:nil];
    s.cancelButtonIndex = [s addButtonWithTitle:WAT(@"Annulla")]; s.tag = kSheetClear;
    if (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad) [s showFromRect:_bar.frame inView:self.view animated:YES]; else [s showInView:self.view];
  }
}

- (void)blockUnknown {
  UIAlertView *a = [[UIAlertView alloc] initWithTitle:WAT(@"Bloccare questo contatto?") message:WAT(@"Non riceverai più i suoi messaggi e le sue chiamate.") delegate:self cancelButtonTitle:WAT(@"Annulla") otherButtonTitles:WAT(@"Blocca"), nil]; a.tag = 7702; [a show];      // ask first; the real block happens in alertView:clickedButtonAtIndex:
}
- (void)doBlockUnknown {
  [WASettings setBlocked:YES name:_chat.name phone:_chat.phone];
  [self setUnknownVisible:NO];
  [self updateBlockedBar];
  [WAUI alert:[NSString stringWithFormat:WAT(@"%@ has been blocked."), _chat.name]];
}

#pragma mark - layout / rotation

- (void)layoutChat {
  if (!_table) return;
  CGFloat w = self.view.bounds.size.width, h = self.view.bounds.size.height;
  CGFloat rh = _replyTo ? kReplyH : 0;
  CGFloat uh = _unknownShown ? kUnknownH : 0;
  CGFloat barY = h - kBarH - _kbOver;
  _bar.frame = CGRectMake(0, barY, w, kBarH);
  if (_selBar) _selBar.frame = _bar.frame;
  _replyBar.frame = CGRectMake(0, barY - rh, w, rh);
  _unknownBar.frame = CGRectMake(0, 0, w, uh);
  _table.frame = CGRectMake(0, uh, w, MAX(0, barY - rh - uh));          // never extends under the input bar / reply bar
}

- (void)willRotateToInterfaceOrientation:(UIInterfaceOrientation)o duration:(NSTimeInterval)d {
  [self hidePopup];
}
- (void)willAnimateRotationToInterfaceOrientation:(UIInterfaceOrientation)o duration:(NSTimeInterval)d {
  [self updateHeader];
}
- (void)didRotateFromInterfaceOrientation:(UIInterfaceOrientation)from {
  _lastTableW = 0;                 // force bubble heights/frames to be recomputed for the new width
  [self updateHeader];
  [self.view setNeedsLayout];
}

- (void)viewDidLayoutSubviews {
  [super viewDidLayoutSubviews];
  [self layoutChat];
  CGFloat tw = _table.bounds.size.width;
  if (fabs(_lastTableW - tw) > 1) {
    _lastTableW = tw;
    [self updateHeader];
    [_table reloadData];
    [self updateFooter];
    [self scrollBottom:NO];
  }
}

#pragma mark - keyboard, store, typing

- (void)kb:(NSNotification *)n {
  if (!self.view.window) return;
  NSDictionary *u = [n userInfo];
  CGRect kf = [[u objectForKey:UIKeyboardFrameEndUserInfoKey] CGRectValue];
  kf = [self.view.window convertRect:kf fromWindow:nil];
  kf = [self.view convertRect:kf fromView:nil];
  _kbOver = [n.name isEqualToString:UIKeyboardWillHideNotification] ? 0 : MAX(0, self.view.bounds.size.height - kf.origin.y);
  NSTimeInterval d = [[u objectForKey:UIKeyboardAnimationDurationUserInfoKey] doubleValue];
  [UIView animateWithDuration:d animations:^{ [self layoutChat]; }];
  [self scrollBottom:NO];
}

static BOOL sSwipeDeleting;
// Receipts and sync post many notifications in a burst: handle them once, a moment later.
- (void)storeChanged:(NSNotification *)n {
  if (sSwipeDeleting) return;
  if (n.object && n.object != _chat) return;
  [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(storeChangedNow) object:nil];
  [self performSelector:@selector(storeChangedNow) withObject:nil afterDelay:0.12];
}
- (void)storeChangedNow {
  if (sSwipeDeleting) return;
  if (_table && (_table.dragging || _table.decelerating)) {       // never rebuild or reload while the finger scrolls: that was the micro-stutter; redo it once the list is still
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(storeChangedNow) object:nil];
    [self performSelector:@selector(storeChangedNow) withObject:nil afterDelay:0.4];
    return;
  }
  if (self.isViewLoaded && self.view.window && [UIApplication sharedApplication].applicationState == UIApplicationStateActive) [[WAPairing live] sendReadForChat:_chat];
  [self updateBlockedBar];
  if (![[WAStore shared].chats containsObject:_chat]) {          // this chat was deleted from the list
    AppDelegate *ad = (AppDelegate *)[UIApplication sharedApplication].delegate;
    if (ad.split) [ad showEmptyDetail];
    else if (self.navigationController.topViewController == self) [self.navigationController popViewControllerAnimated:NO];
    return;
  }
  NSArray *old = _items;
  [self rebuildItems];
  NSUInteger oc = [old count], nc = [_items count];
  BOOL visible = (self.view.window != nil);
  BOOL consistent = visible && ((NSUInteger)[_table numberOfRowsInSection:0] == nc || (NSUInteger)[_table numberOfRowsInSection:0] == oc);
  BOOL prefix = YES;
  for (NSUInteger i = 0; i < MIN(oc, nc) && prefix; i++) prefix = SameItem([old objectAtIndex:i], [_items objectAtIndex:i]);
  if (!consistent || !prefix || nc < oc) {
    [_table reloadData];
  } else if (nc > oc) {            // insert only the new rows: existing bubbles never reload, so none flicker
    if ((NSUInteger)[_table numberOfRowsInSection:0] == oc) {
      NSMutableArray *ips = [NSMutableArray array];
      for (NSUInteger i = oc; i < nc; i++) [ips addObject:[NSIndexPath indexPathForRow:i inSection:0]];
      [_table insertRowsAtIndexPaths:ips withRowAnimation:UITableViewRowAnimationNone];
    } else {
      [_table reloadData];
    }
    [self scrollBottom:YES];
  } else {                         // same rows: delivery ticks / map preview changed, refresh the visible bubbles only
    NSArray *vis = [_table indexPathsForVisibleRows];
    if ([vis count]) { CGPoint ko = _table.contentOffset; [_table reloadRowsAtIndexPaths:vis withRowAnimation:UITableViewRowAnimationNone]; if (_table.contentOffset.y != ko.y) [_table setContentOffset:ko animated:NO]; }
  }
  _chat.unread = 0;
  [self refreshStatus];
}

- (void)typingChanged:(NSNotification *)n {
  if (n.object != _chat) return;
  _inTyping = [[[n userInfo] objectForKey:@"typing"] boolValue];
  [self updateFooter];
  [self refreshStatus];
  [self scrollBottom:YES];
}

- (void)toggleEmoji {
  _emojiOn = !_emojiOn;
  if (_emojiOn && !_emojiPanel) { _emojiPanel = [[WAEmojiPanel alloc] initWithWidth:self.view.bounds.size.width]; _emojiPanel.delegate = self; }
  _field.inputView = _emojiOn ? _emojiPanel : nil;
  [_emojiBtn setImage:[WAIcons emojiButton:_emojiOn] forState:UIControlStateNormal];
  if ([_field isFirstResponder]) [_field reloadInputViews]; else [_field becomeFirstResponder];
}
- (void)emojiPanel:(id)panel didPick:(NSString *)emoji {
  if (panel == _reactPanel) {                                  // reaction picked with "+"
    WAMessage *rm = _target; CGPoint rc = CGPointMake(self.view.bounds.size.width / 2, self.view.bounds.size.height / 2);
    [self closeReactPicker]; _target = nil;
    if (rm && [emoji length] && [self setReaction:emoji onMessage:rm]) [self floatEmoji:emoji from:rc];
    return;
  }
  UITextRange *r = [_field selectedTextRange];
  if (r) [_field replaceRange:r withText:emoji]; else _field.text = [_field.text stringByAppendingString:emoji];
  [self fieldChanged];
}
- (void)emojiPanelDidDelete:(id)panel { if (panel == _reactPanel) return; [_field deleteBackward]; [self fieldChanged]; }

- (void)fieldChanged {
  BOOL has = [_field.text length] > 0;
  _sendBtn.hidden = !has; _micBtn.hidden = has;
}   // our own typing is never shown in the conversation

- (void)updateFooter {
  CGFloat w = _table.bounds.size.width;
  CGFloat h = _inTyping ? 54 : 0;                              // "typing..." only when the OTHER person writes
  if (h == 0) { _table.tableFooterView = nil; return; }
  UIView *f = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, h)];
  CGFloat y = 0;
  if (_inTyping) { WATypingView *v = [[WATypingView alloc] initWithWidth:w outgoing:NO]; v.frame = CGRectMake(0, y, w, 54); [f addSubview:v]; }
  _table.tableFooterView = f;
}

- (void)scrollBottom:(BOOL)animated {
  NSInteger c = [_items count];
  if (_table.tableFooterView) {
    CGFloat y = _table.contentSize.height - _table.bounds.size.height + _table.contentInset.bottom;
    if (y > 0) [_table setContentOffset:CGPointMake(0, y) animated:animated];
  } else if (c > 0 && [_table numberOfRowsInSection:0] == c) {
    [_table scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:c - 1 inSection:0] atScrollPosition:UITableViewScrollPositionBottom animated:animated];
  }
}

#pragma mark - table

- (void)scrollViewDidScroll:(UIScrollView *)sv {
  if (sv != _table || _winLoading || sv.contentOffset.y > 120 || _winLimit >= [_chat.messages count] || !sv.dragging) return;
  _winLoading = YES;
  CGFloat oldH = sv.contentSize.height, oldY = sv.contentOffset.y;
  _winLimit += 50;
  [self rebuildItems];
  [_table reloadData];
  CGFloat dh = _table.contentSize.height - oldH; if (dh > 0) _table.contentOffset = CGPointMake(0, oldY + dh);
  _winLoading = NO;
}

- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return [_items count]; }

- (CGFloat)tableView:(UITableView *)t heightForRowAtIndexPath:(NSIndexPath *)ip {
  WAMessage *m = [self itemAtRow:ip.row];
  if (!m) return 44;
  return [WAMessageCell heightForMessage:m width:t.bounds.size.width];
}

- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
  WAMessageCell *c = (WAMessageCell *)[t dequeueReusableCellWithIdentifier:@"m"];
  if (!c) c = [[WAMessageCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"m"];
  WAMessage *m = [self itemAtRow:ip.row];
  if (m) [c configure:m width:t.bounds.size.width];
  c.contentView.userInteractionEnabled = !_selMode;          // while selecting, the whole row takes the tap
  c.contentView.backgroundColor = (_selMode && m && [_sel containsObject:m]) ? [UIColor colorWithRed:0.20 green:0.50 blue:1.0 alpha:0.30] : [UIColor clearColor];
  return c;
}

- (BOOL)tableView:(UITableView *)t canEditRowAtIndexPath:(NSIndexPath *)ip {
  WAMessage *m = [self itemAtRow:ip.row];
  return NO;      // the built-in swipe (works in both directions) clashed with swipe-right-to-reply: handled by swipeReply:
}
- (UITableViewCellEditingStyle)tableView:(UITableView *)t editingStyleForRowAtIndexPath:(NSIndexPath *)ip { return UITableViewCellEditingStyleDelete; }
- (NSString *)tableView:(UITableView *)t titleForDeleteConfirmationButtonForRowAtIndexPath:(NSIndexPath *)ip { return WAT(@"Elimina"); }
- (void)tableView:(UITableView *)t commitEditingStyle:(UITableViewCellEditingStyle)style forRowAtIndexPath:(NSIndexPath *)ip {
  if (style != UITableViewCellEditingStyleDelete) return;
  WAMessage *m = [self itemAtRow:ip.row]; if (!m) return;
  NSArray *old = _items;
  sSwipeDeleting = YES;
  [[WAStore shared] removeMessage:m fromChat:_chat];                 // local delete ("elimina per me")
  sSwipeDeleting = NO;
  [self rebuildItems];
  NSMutableArray *gone = [NSMutableArray array]; NSUInteger i, j = 0;
  for (i = 0; i < [old count]; i++) {
    if (j < [_items count] && SameItem([old objectAtIndex:i], [_items objectAtIndex:j])) j++;
    else [gone addObject:[NSIndexPath indexPathForRow:i inSection:0]];
  }
  if ((NSUInteger)[t numberOfRowsInSection:0] != [old count] || ![gone count]) { [t reloadData]; return; }
  [t beginUpdates];
  [t deleteRowsAtIndexPaths:gone withRowAnimation:UITableViewRowAnimationLeft];     // slides out to the left
  [t endUpdates];
}

- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
  [t deselectRowAtIndexPath:ip animated:NO];
  [_field resignFirstResponder];
  WAMessage *m = [self itemAtRow:ip.row];
  if (!m || m.kind == WAKindDate || m.kind == WAKindSystem) return;
  if (_selMode) { [self toggleSelect:m]; return; }
  // Slight delay so a double-tap (reaction) can cancel the single-tap action.
  [NSObject cancelPreviousPerformRequestsWithTarget:self];
  [self performSelector:@selector(openMessage:) withObject:m afterDelay:0.3];
}

- (void)tapSpy:(UITapGestureRecognizer *)g { _lastTap = [g locationInView:_table]; }

static BOOL Owned(WAChat *c, WAMessage *m) { return m.kind == WAKindAlbum ? ([m.albumItems count] && [c.messages containsObject:[m.albumItems objectAtIndex:0]]) : [c.messages containsObject:m]; }

- (void)openAlbum:(WAMessage *)al {
  NSIndexPath *ip = [_table indexPathForRowAtPoint:_lastTap];
  WAMessageCell *cell = ip ? (WAMessageCell *)[_table cellForRowAtIndexPath:ip] : nil;
  int tile = [cell respondsToSelector:@selector(tileIndexAtPoint:inView:)] ? [cell tileIndexAtPoint:_lastTap inView:_table] : 0;
  if (tile < 0) tile = 0;
  WAMessage *hit = [al.albumItems objectAtIndex:MIN((NSUInteger)tile, [al.albumItems count] - 1)];
  if ([hit.videoPath length]) { [self openMessage:hit]; return; }
  NSMutableArray *imgs = [NSMutableArray array]; NSUInteger start = 0;
  for (WAMessage *it in al.albumItems) {
    [it ensureImage]; if ([it.videoPath length] || !it.image) continue;
    if (it == hit) start = [imgs count];
    [imgs addObject:it.image];
  }
  if (![imgs count]) return;
  PhotoPagerViewController *v = [[PhotoPagerViewController alloc] initWithImages:imgs index:start];
  [self presentViewController:[[UINavigationController alloc] initWithRootViewController:v] animated:YES completion:nil];
}

- (void)openMessage:(WAMessage *)m {
  if (m.kind == WAKindAlbum) { if (Owned(_chat, m)) [self openAlbum:m]; return; }
  if (![_chat.messages containsObject:m]) return;
  if (_chat.isGroup && !m.outgoing && [m.senderPhone length]) {      // tap on the sender picture: that person's info, with a shortcut to write to them
    NSIndexPath *aip = [_table indexPathForRowAtPoint:_lastTap]; WAMessageCell *ac = aip ? (WAMessageCell *)[_table cellForRowAtIndexPath:aip] : nil;
    if ([ac respondsToSelector:@selector(avatarHitAtPoint:inView:)] && [ac avatarHitAtPoint:_lastTap inView:_table]) {
      WAChat *pc = [[WAStore shared] chatForPhone:m.senderPhone create:NO];
      if (!pc) {                                                  // no private chat yet: show the info of a temporary one, nothing is added to the chat list until "Scrivi" is tapped
        NSString *ph = m.senderPhone, *cn = [WAContacts nameForPhone:ph];
        pc = [[WAChat alloc] init]; pc.chatId = [@"tmp" stringByAppendingString:ph]; pc.phone = ph; pc.messages = [NSMutableArray array];
        pc.name = cn ? cn : ([m.senderName length] ? m.senderName : [@"+" stringByAppendingString:ph]);
      }
      if (pc) { [_field resignFirstResponder]; AppDelegate *adg = (AppDelegate *)[UIApplication sharedApplication].delegate; if (adg.split) { [adg showInfoForChat:pc writeShortcut:YES]; return; } ContactInfoViewController *civ = [[ContactInfoViewController alloc] initWithChat:pc]; civ.writeShortcut = YES; [self.navigationController pushViewController:civ animated:YES]; return; }
    }
  }
  if (!m.outgoing && m.replyStatus && [m.replyId length]) {         // status mention: tap opens that status
    WAStatus *hit = nil; for (WAStatus *ws in [WAStatusStore shared].items) if ([ws.sid isEqualToString:m.replyId]) { hit = ws; break; }
    if (hit) {
      NSMutableArray *grp = [NSMutableArray array]; NSUInteger st = 0;
      for (WAStatus *ws in [WAStatusStore shared].items) if (ws == hit || (!ws.mine && [ws.phone length] && [ws.phone isEqualToString:hit.phone])) { if (ws == hit) st = [grp count]; [grp addObject:ws]; }
      StatusPlayerViewController *pv = [[StatusPlayerViewController alloc] initWithStatuses:grp startIndex:st];
      [self presentViewController:pv animated:YES completion:nil];
    } else [WAUI alert:WAT(@"Lo stato non \u00e8 pi\u00f9 disponibile (dura 24 ore).")];
    return;
  }
  if (WAIsClipped(m)) {                                             // "Continua a leggere": expand the long text in place
    m.expanded = YES;
    NSIndexPath *eip = [_table indexPathForRowAtPoint:_lastTap];
    if (eip) [_table reloadRowsAtIndexPaths:[NSArray arrayWithObject:eip] withRowAnimation:UITableViewRowAnimationNone]; else [_table reloadData];
    return;
  }
  { NSIndexPath *rip = [_table indexPathForRowAtPoint:_lastTap]; WAMessageCell *rc = rip ? (WAMessageCell *)[_table cellForRowAtIndexPath:rip] : nil;
    if ([m.reactions count] && [rc respondsToSelector:@selector(reactionHitAtPoint:inView:)] && [rc reactionHitAtPoint:_lastTap inView:_table]) { [self showReactionsOf:m]; return; } }
  if (m.kind == WAKindText && [LinksIn(m.text) count]) { [self openLinksOf:m]; return; }
  if (m.kind == WAKindLocation) {
    // Real destination coordinates in the Apple Maps URL scheme.
    NSString *u = [NSString stringWithFormat:@"http://maps.apple.com/?daddr=%.6f,%.6f", m.latitude, m.longitude];
    NSURL *url = [NSURL URLWithString:u];
    if (url && ![[UIApplication sharedApplication] openURL:url]) [WAUI alert:WAT(@"Could not open Maps.")];
  } else if (m.kind == WAKindImage && [m.videoPath length]) {
    if (![[NSFileManager defaultManager] fileExistsAtPath:m.videoPath]) { [WAUI alert:WAT(@"Video non disponibile.")]; return; }
    if (!m.gif && !m.viewOnce && WALooksLikeGif(m.videoPath)) { m.gif = YES; [[NSNotificationCenter defaultCenter] postNotificationName:WAStoreChanged object:_chat]; return; }   // from now on it loops in the bubble
    if (m.gif) {                                                      // GIF: a tap pauses / resumes it in the bubble, no player
      NSIndexPath *gip = [_table indexPathForRowAtPoint:_lastTap]; WAMessageCell *gc = gip ? (WAMessageCell *)[_table cellForRowAtIndexPath:gip] : nil;
      if ([gc respondsToSelector:@selector(toggleGif)] && [gc toggleGif]) return;
    }
    void (^once)(void) = nil; if (m.viewOnce && !m.outgoing) once = ^{ [self consumeViewOnce:m]; };
    WAPlayVideo(self, m.videoPath, once);
  } else if (m.kind == WAKindDocument) {
    NSString *fp = [m docFullPath];
    if (!fp && m.dlBusy && m.docTask) {                                  // downloading: pause / resume / cancel
      _dlMsg = m;
      UIActionSheet *as = [[UIActionSheet alloc] initWithTitle:m.docName delegate:self cancelButtonTitle:WAT(@"Continua") destructiveButtonTitle:WAT(@"Annulla download") otherButtonTitles:(m.docPaused ? WAT(@"Riprendi") : WAT(@"Pausa")), nil];
      as.tag = 7790; [as showInView:self.view]; return;
    }
    if (!fp) { [[WAPairing live] downloadDocument:m chat:_chat]; return; }
    _dic = [UIDocumentInteractionController interactionControllerWithURL:[NSURL fileURLWithPath:fp]];
    _dic.delegate = self; _dic.name = m.docName;
    CGRect r = [_table convertRect:CGRectMake(_lastTap.x - 20, _lastTap.y - 20, 40, 40) toView:self.view];
    if (![_dic presentPreviewAnimated:YES]) {                           // no preview for this type (zip, rar...): offer "Open in..." with the installed apps
      if (![_dic presentOpenInMenuFromRect:r inView:self.view animated:YES]) [WAUI alert:[NSString stringWithFormat:WAT(@"Nessuna app per aprire questo file. Lo trovi in Documents/WALegacy Downloads: %@"), m.docName]];
    }
  } else if (m.kind == WAKindContact) {
    if ([m.contactSaved boolValue]) {                                   // "Scrivi"
      WAChat *dest = [[WAStore shared] chatNamed:m.contactName create:YES];
      dest.archived = NO;
      [(AppDelegate *)[UIApplication sharedApplication].delegate openChat:dest];
    } else {                                                            // "Salva contatto"
      _savingCard = m;
      [self presentNewPersonName:m.contactName phone:m.contactPhone];
    }
  } else if (m.kind == WAKindImage && ([m ensureImage], YES) && m.image) {
    PhotoViewerViewController *v = [[PhotoViewerViewController alloc] initWithImage:m.image];
    [self presentViewController:[[UINavigationController alloc] initWithRootViewController:v] animated:YES completion:nil];
    if (m.viewOnce && !m.outgoing) [self consumeViewOnce:m];            // photo "view once": gone after it was opened
  } else if ([m.reactions count]) {
    ReactionsViewController *r = [[ReactionsViewController alloc] initWithMessage:m];
    [self presentViewController:[[UINavigationController alloc] initWithRootViewController:r] animated:YES completion:nil];
  }
}

// A photo or video sent "view once" is erased from the phone after the person opened it (the bubble stays as a note, like WhatsApp).
- (void)consumeViewOnce:(WAMessage *)m {
  NSFileManager *fm = [NSFileManager defaultManager]; NSString *dd = [WASettings documentsPath];
  BOOL vid = [m.videoPath length] > 0;
  if ([m.mediaFile length]) [fm removeItemAtPath:[dd stringByAppendingPathComponent:m.mediaFile] error:NULL];
  if (vid) { NSString *vp = [m.videoPath isAbsolutePath] ? m.videoPath : [dd stringByAppendingPathComponent:m.videoPath]; [fm removeItemAtPath:vp error:NULL]; [fm removeItemAtPath:[vp stringByAppendingString:@".jpg"] error:NULL]; }
  m.image = nil; m.lazyImagePath = nil; m.videoPath = nil; m.mediaFile = nil; m.pendingDl = nil;
  m.kind = WAKindText; m.mediaTag = 0; m.viewOnce = NO;
  m.text = vid ? WAT(@"\u2460  Video aperto") : WAT(@"\u2460  Foto aperta");
  [[NSNotificationCenter defaultCenter] postNotificationName:WAStoreChanged object:_chat];
}

#pragma mark - search in chat

- (void)toggleSearch {
  if (_searchBox) { [self closeSearch]; return; }
  [_field resignFirstResponder];
  CGFloat w = self.view.bounds.size.width;
  _searchBox = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 44)];
  _searchBox.autoresizingMask = UIViewAutoresizingFlexibleWidth; _searchBox.backgroundColor = [UIColor colorWithWhite:0.1 alpha:0.96];
  _sbar = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, w - 100, 44)];
  _sbar.autoresizingMask = UIViewAutoresizingFlexibleWidth; _sbar.delegate = self; _sbar.barStyle = UIBarStyleBlack; _sbar.placeholder = WAT(@"Cerca nella chat");
  _sbar.autocapitalizationType = UITextAutocapitalizationTypeNone;
  [_searchBox addSubview:_sbar];
  NSArray *tt = [NSArray arrayWithObjects:@"\u25B2", @"\u25BC", @"\u2715", nil]; SEL sels[3] = {@selector(hitOlder), @selector(hitNewer), @selector(closeSearch)};
  for (int i = 0; i < 3; i++) {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom]; b.frame = CGRectMake(w - 98 + i * 32, 6, 30, 32); b.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    [b setTitle:[tt objectAtIndex:i] forState:UIControlStateNormal]; b.titleLabel.font = [UIFont boldSystemFontOfSize:16];
    [b addTarget:self action:sels[i] forControlEvents:UIControlEventTouchUpInside]; [_searchBox addSubview:b];
  }
  [self.view addSubview:_searchBox];
  [_sbar becomeFirstResponder];
}
- (void)closeSearch {
  [_sbar resignFirstResponder]; [_searchBox removeFromSuperview]; _searchBox = nil; _sbar = nil; _hits = nil;
}
- (void)runSearch:(NSString *)q {
  q = [q stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
  NSMutableArray *h = [NSMutableArray array];
  if ([q length]) for (WAMessage *m in [_chat.messages copy]) {
    NSString *t = m.kind == WAKindPoll ? m.pollQuestion : (m.kind == WAKindDocument ? m.docName : m.text);
    if ([t length] && [t rangeOfString:q options:NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch].location != NSNotFound) [h addObject:m];
  }
  _hits = h; _hitPos = (NSInteger)[h count] - 1;
  if ([h count]) [self showHit]; else if ([q length]) [self showToast:WAT(@"Nessun risultato")];
}
- (void)showToast:(NSString *)t {
  UILabel *l = (UILabel *)[self.view viewWithTag:7702];
  if (!l) {
    l = [[UILabel alloc] initWithFrame:CGRectMake(0, 50, 110, 26)]; l.tag = 7702; l.textAlignment = NSTextAlignmentCenter; l.font = [UIFont boldSystemFontOfSize:14]; l.textColor = [UIColor whiteColor];
    l.backgroundColor = [UIColor colorWithWhite:0 alpha:0.75]; l.layer.cornerRadius = 13; l.clipsToBounds = YES; l.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    [self.view addSubview:l];
  }
  l.text = t; l.center = CGPointMake(self.view.bounds.size.width / 2, 63); l.alpha = 1; [self.view bringSubviewToFront:l];
  [UIView animateWithDuration:0.4 delay:1.6 options:0 animations:^{ l.alpha = 0; } completion:nil];
}
- (void)showHit {
  if (_hitPos < 0 || _hitPos >= (NSInteger)[_hits count]) return;
  WAMessage *m = [_hits objectAtIndex:_hitPos];
  NSUInteger n = [_chat.messages count], idx = [_chat.messages indexOfObject:m];
  if (idx == NSNotFound) return;
  if (n - idx > _winLimit) { _winLimit = n - idx + 10; [self rebuildItems]; [_table reloadData]; }
  NSUInteger row = [_items indexOfObject:m]; if (row == NSNotFound) return;
  NSIndexPath *ip = [NSIndexPath indexPathForRow:(NSInteger)row inSection:0];
  [_table scrollToRowAtIndexPath:ip atScrollPosition:UITableViewScrollPositionMiddle animated:NO];
  [self showToast:[NSString stringWithFormat:@"%ld / %lu", (long)(_hitPos + 1), (unsigned long)[_hits count]]];
  UITableViewCell *cell = [_table cellForRowAtIndexPath:ip];
  if (cell) {
    UIView *flash = [[UIView alloc] initWithFrame:cell.bounds]; flash.userInteractionEnabled = NO; flash.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    flash.backgroundColor = [UIColor colorWithRed:1 green:0.85 blue:0.2 alpha:0.35]; [cell addSubview:flash];
    [UIView animateWithDuration:1.4 animations:^{ flash.alpha = 0; } completion:^(BOOL f) { [flash removeFromSuperview]; }];
  }
}
- (void)hitOlder { if (![_hits count]) return; _hitPos = _hitPos <= 0 ? (NSInteger)[_hits count] - 1 : _hitPos - 1; [_sbar resignFirstResponder]; [self showHit]; }
- (void)hitNewer { if (![_hits count]) return; _hitPos = _hitPos >= (NSInteger)[_hits count] - 1 ? 0 : _hitPos + 1; [_sbar resignFirstResponder]; [self showHit]; }
- (void)searchBar:(UISearchBar *)sb textDidChange:(NSString *)t { [self runSearch:t]; }
- (void)searchBarSearchButtonClicked:(UISearchBar *)sb { [sb resignFirstResponder]; }

#pragma mark - sending

- (UIViewController *)documentInteractionControllerViewControllerForPreview:(UIDocumentInteractionController *)c { return self; }

static NSString *Snippet(WAMessage *m) {
  if (m.kind == WAKindDocument) return m.docName ? m.docName : WAT(@"Documento");
  if (m.kind == WAKindImage) return [m.videoPath length] ? WAT(@"Video") : WAT(@"Photo");
  if (m.kind == WAKindContact) return WAT(@"Contact");
  if (m.kind == WAKindPoll) return WAT(@"Poll");
  if (m.kind == WAKindLocation) return WAT(@"Location");
  if (m.kind == WAKindUnsupported) return WAT(@"Unsupported message");
  if (m.kind == WAKindAudio) return [m.audioTitle length] ? m.audioTitle : WAT(@"Voice message");
  NSString *t = [(m.text ? m.text : @"") stringByReplacingOccurrencesOfString:@"\n" withString:@" "];
  return [t length] > 100 ? [t substringToIndex:100] : t;
}

- (void)deliver:(WAMessage *)m {
  if (!m) return;
  if (_replyTo) {
    m.replyName = _replyTo.outgoing ? WAT(@"You") : _chat.name;
    m.replyText = Snippet(_replyTo);
    m.replyId = _replyTo.msgId; m.replyFromMe = _replyTo.outgoing;
    m.replyParticipant = _replyTo.outgoing ? nil : ([_replyTo.senderPhone length] ? _replyTo.senderPhone : _chat.phone);
    [self cancelReply];
  }
  [[WAConnection shared] sendMessage:m inChat:_chat];
}

- (void)sendText {
  NSString *t = [_field.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
  if (![t length]) return;
  _field.text = @"";
  [self fieldChanged];
  [self deliver:[WAMessage text:t outgoing:YES]];
}
- (BOOL)textFieldShouldReturn:(UITextField *)f { [self sendText]; return NO; }
- (void)sendText:(NSString *)t { if ([t length]) [self deliver:[WAMessage text:t outgoing:YES]]; }

- (void)showInfo {
  [_field resignFirstResponder];
  AppDelegate *adi = (AppDelegate *)[UIApplication sharedApplication].delegate;
  if (adi.split) { [adi toggleInfoForChat:_chat]; return; }                  // iPad: info in the column on the right
  ContactInfoViewController *v = [[ContactInfoViewController alloc] initWithChat:_chat];
  [self.navigationController pushViewController:v animated:YES];
}

- (void)voiceCall { WAOfferSystemCall(_chat, NO); }
- (void)videoCall { WAOfferSystemCall(_chat, YES); }

#pragma mark - swipe right to reply

- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)g {
  if (![g isKindOfClass:[UIPanGestureRecognizer class]]) return YES;
  CGPoint v = [(UIPanGestureRecognizer *)g velocityInView:_table];
  if (!(fabsf((float)v.x) > fabsf((float)v.y) * 1.6f)) return NO;
  NSIndexPath *ip = [_table indexPathForRowAtPoint:[g locationInView:_table]];
  WAMessage *m = ip ? [self itemAtRow:ip.row] : nil;
  if (!m || m.kind == WAKindSystem || m.kind == WAKindDate) return NO;
  if (v.x > 0) return m.kind != WAKindUnsupported && m.kind != WAKindAlbum;    // right: reply
  return YES;                                                                  // left: delete
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)a shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)b { return [a isKindOfClass:[UIPanGestureRecognizer class]]; }

- (void)swipeReply:(UIPanGestureRecognizer *)g {
  static UILabel *arrow = nil; static UIView *moving = nil; static NSIndexPath *sip = nil; static int dir = 0;
  if (_selMode) return;
  CGFloat raw = [g translationInView:_table].x;
  if (g.state == UIGestureRecognizerStateBegan) {
    sip = [_table indexPathForRowAtPoint:[g locationInView:_table]];
    UITableViewCell *c = sip ? [_table cellForRowAtIndexPath:sip] : nil; moving = c ? c.contentView : nil;
    dir = raw >= 0 ? 1 : -1;
    if (!arrow) { arrow = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 32, 32)]; arrow.textAlignment = NSTextAlignmentCenter; arrow.font = [UIFont boldSystemFontOfSize:20]; arrow.textColor = [UIColor whiteColor]; arrow.layer.cornerRadius = 16; arrow.clipsToBounds = YES; }
    arrow.text = dir > 0 ? @"\u2190" : @"X"; arrow.backgroundColor = dir > 0 ? [UIColor colorWithWhite:0.55 alpha:1] : [UIColor colorWithRed:0.8 green:0.2 blue:0.2 alpha:1];
    if (c) { arrow.center = CGPointMake(dir > 0 ? 26 : c.bounds.size.width - 26, c.frame.size.height / 2); arrow.alpha = 0; [c insertSubview:arrow atIndex:0]; }
    return;
  }
  CGFloat dx = raw * dir; if (dx < 0) dx = 0; if (dx > 90) dx = 90 + (dx - 90) * 0.2f;
  if (g.state == UIGestureRecognizerStateChanged) {
    if (moving) { CGRect f = moving.frame; f.origin.x = dx * dir; moving.frame = f; arrow.alpha = MIN(1, dx / 60); }
  } else {
    BOOL fire = g.state == UIGestureRecognizerStateEnded && dx > 60 && sip;
    UIView *mv = moving; UIView *ar = arrow; NSIndexPath *ip = sip; int d = dir; moving = nil; sip = nil;
    [UIView animateWithDuration:0.2 animations:^{ if (mv) { CGRect f = mv.frame; f.origin.x = 0; mv.frame = f; } ar.alpha = 0; } completion:^(BOOL fin) { [ar removeFromSuperview]; }];
    if (fire) { WAMessage *m = [self itemAtRow:ip.row]; if (m) { if (d > 0) [self startReply:m]; else [self askDeleteScope:m]; } }
  }
}

#pragma mark - reply

- (void)startReply:(WAMessage *)m {
  _replyTo = m;
  _replyName.text = m.outgoing ? WAT(@"You") : _chat.name;
  _replyText.text = Snippet(m);
  _replyBar.hidden = NO;
  [self layoutChat];
  [_field becomeFirstResponder];
  [self scrollBottom:NO];
}

- (void)cancelReply {
  _replyTo = nil;
  _replyBar.hidden = YES;
  [self layoutChat];
}

#pragma mark - attachments

- (void)attach {
  [_field resignFirstResponder];
  UIActionSheet *s = [[UIActionSheet alloc] initWithTitle:nil delegate:self cancelButtonTitle:WAT(@"Annulla") destructiveButtonTitle:nil
    otherButtonTitles:WAT(@"Acquisisci foto o video"), WAT(@"Foto o video"), WAT(@"Audio"), WAT(@"Posizione"), WAT(@"Contatto"), WAT(@"Sondaggio"), WAT(@"Documento"), nil];
  s.tag = kSheetAttach;
  s.actionSheetStyle = UIActionSheetStyleBlackTranslucent;
  if (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad) [s showFromRect:_attachBtn.frame inView:_bar animated:YES];
  else [s showInView:self.view];
}

- (void)actionSheet:(UIActionSheet *)s clickedButtonAtIndex:(NSInteger)i {
  if (i == s.cancelButtonIndex) { if (s.tag == kSheetMessage || s.tag == kSheetDelete) _target = nil; return; }
  if (s.tag == 7790) { WAMessage *dm = _dlMsg; _dlMsg = nil; if (!dm) return; if (i == s.destructiveButtonIndex) [[WAPairing live] cancelDocument:dm chat:_chat]; else if (dm.docPaused) [[WAPairing live] resumeDocument:dm chat:_chat]; else [[WAPairing live] pauseDocument:dm chat:_chat]; return; }
  if (s.tag == kSheetLinks) { if (i >= 0 && i < (NSInteger)[_links count]) [WALinkOpener open:[_links objectAtIndex:i]]; return; }
  if (s.tag == kSheetMessage) { [self messageMenuChose:[s buttonTitleAtIndex:i]]; return; }
  if (s.tag == kSheetClear) { if (i == s.destructiveButtonIndex) [[WAStore shared] clearChat:_chat]; return; }
  if (s.tag == kSheetDelete) { [self deleteChose:[s buttonTitleAtIndex:i]]; return; }
  // Present from didDismiss so the action sheet is fully gone first (presenting while it animates out can crash on iOS 6).
  NSInteger idx = i;
  dispatch_async(dispatch_get_main_queue(), ^{
    if (idx == 0) [self pick:UIImagePickerControllerSourceTypeCamera];
    else if (idx == 1) [self pickMulti];
    else if (idx == 2) [self pickAudio];
    else if (idx == 3) [self sendLocation];
    else if (idx == 4) [self sendContact];
    else if (idx == 5) [self newPoll];
    else if (idx == 6) [self pickDocument];
  });
}

// Sticker tray: the stickers received so far (their original WebP is kept), sent again as real stickers.
- (void)pickSticker {
  if (self.presentedViewController || _pop) return;
  WAStickerPickerViewController *sp = [[WAStickerPickerViewController alloc] init];
  __weak ChatViewController *ws = self;
  sp.completion = ^(NSString *rawPath, NSString *pngPath) {
    UIImage *img = [UIImage imageWithContentsOfFile:pngPath];
    if (!img) return;
    WAMessage *m = [[WAMessage alloc] init]; m.kind = WAKindImage; m.sticker = YES; m.outgoing = YES; m.image = img; m.stickerSrc = rawPath; m.date = [NSDate date];
    [ws deliver:m];
  };
  UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:sp];
  nav.navigationBar.barStyle = UIBarStyleBlack;
  if (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad) nav.modalPresentationStyle = UIModalPresentationFormSheet;
  [self presentViewController:nav animated:YES completion:nil];
}

// Library picker with multiple selection; photos and videos are then sent one after the other.
- (void)pickMulti {
  if (self.presentedViewController || _pop) return;
  WAMultiPickerViewController *mp = [[WAMultiPickerViewController alloc] initWithMax:30 completion:^(NSArray *assets) { [self sendAssets:assets index:0]; }];
  UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:mp];
  nav.navigationBar.barStyle = UIBarStyleBlack;
  if (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad) nav.modalPresentationStyle = UIModalPresentationFormSheet;
  [self presentViewController:nav animated:YES completion:nil];
}

// One single photo can be cropped before it is sent.
- (void)cropThenSend:(UIImage *)raw {
  if (!raw) return;
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(350 * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{
    WAPhotoCropViewController *cv = [[WAPhotoCropViewController alloc] initWithImage:raw done:^(UIImage *cropped) {
      if (!cropped) return;
      @autoreleasepool {
        UIImage *img = [WAUI scaled:cropped max:1024]; if (!img) return;
        WAMessage *m = [[WAMessage alloc] init]; m.kind = WAKindImage; m.outgoing = YES; m.image = img; m.date = [NSDate date]; [self deliver:m];
      }
    }];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:cv];
    nav.navigationBar.barStyle = UIBarStyleBlack;
    if (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad) nav.modalPresentationStyle = UIModalPresentationFormSheet;
    if (self.presentedViewController) return;
    [self presentViewController:nav animated:YES completion:nil];
  });
}

- (void)sendAssets:(NSArray *)assets index:(NSUInteger)i {
  if (i >= [assets count]) return;
  ALAsset *a = [assets objectAtIndex:i];
  if ([assets count] == 1 && ![[a valueForProperty:ALAssetPropertyType] isEqual:ALAssetTypeVideo]) {
    CGImageRef r0 = [[a defaultRepresentation] fullScreenImage];
    UIImage *one = r0 ? [UIImage imageWithCGImage:r0] : nil;
    if (one) { [self cropThenSend:one]; return; }
  }
  void (^next)(void) = ^{ dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(300 * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{ [self sendAssets:assets index:i + 1]; }); };
  if (![[a valueForProperty:ALAssetPropertyType] isEqual:ALAssetTypeVideo]) {
    @autoreleasepool {
      CGImageRef ref = [[a defaultRepresentation] fullScreenImage];
      if (!ref) ref = [[a defaultRepresentation] fullResolutionImage];
      UIImage *raw = ref ? [UIImage imageWithCGImage:ref] : nil;
      UIImage *img = raw ? [WAUI scaled:raw max:1024] : nil;
      if (img) { WAMessage *m = [[WAMessage alloc] init]; m.kind = WAKindImage; m.outgoing = YES; m.image = img; m.date = [NSDate date]; [self deliver:m]; }
    }
    next();
    return;
  }
  // video: compress (medium quality) into Documents, then send
  NSURL *src = [[a defaultRepresentation] url];
  AVURLAsset *av = [AVURLAsset URLAssetWithURL:src options:nil];
  NSString *dst = [[WASettings documentsPath] stringByAppendingPathComponent:[NSString stringWithFormat:@"vid_%.0f.mp4", [[NSDate date] timeIntervalSince1970] * 1000]];
  [[NSFileManager defaultManager] removeItemAtPath:dst error:nil];
  AVAssetExportSession *ex = [[AVAssetExportSession alloc] initWithAsset:av presetName:AVAssetExportPresetMediumQuality];
  if (!ex) { next(); return; }
  ex.outputURL = [NSURL fileURLWithPath:dst]; ex.outputFileType = AVFileTypeMPEG4; ex.shouldOptimizeForNetworkUse = YES;
  [ex exportAsynchronouslyWithCompletionHandler:^{
    dispatch_async(dispatch_get_main_queue(), ^{
      if (ex.status == AVAssetExportSessionStatusCompleted) [self sendVideoFileAtPath:dst]; else [WAUI alert:WAT(@"Impossibile preparare uno dei video.")];
      next();
    });
  }];
}

- (void)pick:(UIImagePickerControllerSourceType)t {
  if (self.presentedViewController || _pop) return;                         // never present two controllers at once
  if (![UIImagePickerController isSourceTypeAvailable:t]) { [WAUI alert:WAT(@"Non disponibile su questo dispositivo.")]; return; }
  UIImagePickerController *p = [[UIImagePickerController alloc] init];
  p.sourceType = t; p.delegate = self; p.allowsEditing = NO;
  NSArray *types = [UIImagePickerController availableMediaTypesForSourceType:t];     // public.image + public.movie
  if ([types count]) p.mediaTypes = types;
  p.videoQuality = UIImagePickerControllerQualityTypeMedium;
  p.videoMaximumDuration = 120;
  if (t == UIImagePickerControllerSourceTypePhotoLibrary && UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad) {
    _pop = [[UIPopoverController alloc] initWithContentViewController:p];
    _pop.delegate = self;
    [_pop presentPopoverFromRect:_attachBtn.frame inView:_bar permittedArrowDirections:UIPopoverArrowDirectionDown animated:YES];
  } else {
    [self presentViewController:p animated:YES completion:nil];
  }
}

- (void)popoverControllerDidDismissPopover:(UIPopoverController *)pc { if (pc == _pop) { _pop.delegate = nil; _pop = nil; } }

// Image handling: take the image, detach the delegate, dismiss, and only then do the (memory hungry) scaling + sending.
- (void)imagePickerController:(UIImagePickerController *)p didFinishPickingMediaWithInfo:(NSDictionary *)info {
  UIImage *raw = [info objectForKey:UIImagePickerControllerOriginalImage];
  NSString *mt = [info objectForKey:UIImagePickerControllerMediaType];
  NSURL *movie = [mt isEqualToString:@"public.movie"] ? [info objectForKey:UIImagePickerControllerMediaURL] : nil;
  BOOL fromCamera = (p.sourceType == UIImagePickerControllerSourceTypeCamera);      // a photo just taken is sent as it is; only an existing photo can be cropped
  p.delegate = nil;
  void (^send)(void) = ^{
    if (movie) { [self sendVideoAtURL:movie]; return; }
    if (!raw) return;
    @autoreleasepool {
      if (fromCamera) {
        UIImage *img = [WAUI scaled:raw max:1024];
        if (img) { WAMessage *m = [[WAMessage alloc] init]; m.kind = WAKindImage; m.outgoing = YES; m.image = img; m.date = [NSDate date]; [self deliver:m]; }
      } else [self cropThenSend:raw];
    }
  };
  if (_pop) {
    _pop.delegate = nil;
    [_pop dismissPopoverAnimated:YES]; _pop = nil;
    dispatch_async(dispatch_get_main_queue(), send);
  } else {
    [self dismissViewControllerAnimated:YES completion:send];
  }
}
// Copies the picked video into Documents, grabs a poster frame and sends it as a video bubble.
- (void)sendVideoAtURL:(NSURL *)url {
  if (!url) return;
  NSString *dst = [[WASettings documentsPath] stringByAppendingPathComponent:[NSString stringWithFormat:@"vid_%.0f.mov", [[NSDate date] timeIntervalSince1970] * 1000]];
  [[NSFileManager defaultManager] removeItemAtPath:dst error:nil];
  if (![[NSFileManager defaultManager] copyItemAtURL:url toURL:[NSURL fileURLWithPath:dst] error:nil]) { [WAUI alert:WAT(@"Impossibile leggere il video.")]; return; }
  [self sendVideoFileAtPath:dst];
}
- (void)sendVideoFileAtPath:(NSString *)dst {
  UIImage *poster = [WAMedia videoPosterAtPath:dst time:0.5 maxSide:480];         // same proportions as the clip, so the bubble box matches the video
  WAMessage *m = [[WAMessage alloc] init];
  m.kind = WAKindImage; m.outgoing = YES; m.date = [NSDate date];
  m.image = poster ? poster : [WAUI mapPlaceholderSize:CGSizeMake(200, 150)];
  m.videoPath = dst;
  [self deliver:m];
}

- (void)imagePickerControllerDidCancel:(UIImagePickerController *)p {
  p.delegate = nil;
  if (_pop) { _pop.delegate = nil; [_pop dismissPopoverAnimated:YES]; _pop = nil; } else [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)pickAudio {
  if (self.presentedViewController) return;
  MPMediaPickerController *mp = [[MPMediaPickerController alloc] initWithMediaTypes:MPMediaTypeAnyAudio];
  mp.delegate = self; mp.allowsPickingMultipleItems = NO;
  [self presentViewController:mp animated:YES completion:nil];
}
- (void)mediaPickerDidCancel:(MPMediaPickerController *)mp { mp.delegate = nil; [self dismissViewControllerAnimated:YES completion:nil]; }
- (void)mediaPicker:(MPMediaPickerController *)mp didPickMediaItems:(MPMediaItemCollection *)col {
  mp.delegate = nil;
  [self dismissViewControllerAnimated:YES completion:nil];
  if (![col.items count]) return;
  MPMediaItem *it = [col.items objectAtIndex:0];
  NSURL *u = [it valueForProperty:MPMediaItemPropertyAssetURL];
  if (!u) { [WAUI alert:WAT(@"Brano non disponibile (protetto da DRM o solo in iCloud).")]; return; }
  WAMessage *m = [[WAMessage alloc] init];
  m.kind = WAKindAudio; m.outgoing = YES; m.audioPath = [u absoluteString]; m.date = [NSDate date];
  m.duration = [[it valueForProperty:MPMediaItemPropertyPlaybackDuration] doubleValue];
  [WAAudioView extractMetadata:u intoMessage:m];
  if (![m.audioTitle length]) m.audioTitle = [it valueForProperty:MPMediaItemPropertyTitle];
  if (![m.audioArtist length]) m.audioArtist = [it valueForProperty:MPMediaItemPropertyArtist];
  if (![m.audioAlbum length]) m.audioAlbum = [it valueForProperty:MPMediaItemPropertyAlbumTitle];
  [self deliver:m];
}

- (void)sendLocation {
  if (_loc) return;
  if (![CLLocationManager locationServicesEnabled]) { [WAUI alert:WAT(@"Localizzazione non attiva.")]; return; }
  _loc = [[CLLocationManager alloc] init];
  _loc.delegate = self;
  [_loc startUpdatingLocation];
}
- (void)locationManager:(CLLocationManager *)m didUpdateLocations:(NSArray *)locs {
  if (m != _loc) return;
  CLLocation *l = [locs lastObject];
  [m stopUpdatingLocation]; m.delegate = nil; _loc = nil;
  if (!l) return;
  [self deliver:[WAMessage location:l.coordinate.latitude lon:l.coordinate.longitude outgoing:YES]];
}
- (void)locationManager:(CLLocationManager *)m didFailWithError:(NSError *)e {
  [m stopUpdatingLocation]; m.delegate = nil; _loc = nil;
  [WAUI alert:WAT(@"Impossibile ottenere la posizione.")];
}

#pragma mark - polls
- (void)newPoll {
  WAPollViewController *pv = [[WAPollViewController alloc] init];
  pv.completion = ^(NSString *q, NSArray *opts) {
    uint8_t rs[32]; int ri; for (ri = 0; ri < 32; ri++) rs[ri] = (uint8_t)arc4random();
    WAMessage *m = [WAMessage pollQuestion:q options:opts secret:[NSData dataWithBytes:rs length:32] outgoing:YES];
    [self deliver:m];
  };
  UINavigationController *nv = [[UINavigationController alloc] initWithRootViewController:pv];
  nv.navigationBar.tintColor = [WAUI navTint];
  [self presentViewController:nv animated:YES completion:nil];
}

- (void)pickDocument {
  if (self.presentedViewController) return;
  WAFilePickerViewController *p = [[WAFilePickerViewController alloc] initWithPath:nil];
  p.pickHandler = ^(NSString *path) { [self sendDocumentAtPath:path]; };
  [self presentViewController:[[UINavigationController alloc] initWithRootViewController:p] animated:YES completion:nil];
}
- (void)sendDocumentAtPath:(NSString *)src {
  NSFileManager *fm = [NSFileManager defaultManager];
  unsigned long long sz = [[[fm attributesOfItemAtPath:src error:NULL] objectForKey:NSFileSize] unsignedLongLongValue];
  if (sz == 0) { [WAUI alert:WAT(@"File vuoto o non leggibile.")]; return; }
  if (sz > 25ULL * 1024 * 1024) { [WAUI alert:WAT(@"File troppo grande (massimo 25 MB per ora).")]; return; }
  NSString *name = [src lastPathComponent];
  NSString *dir = [[WASettings documentsPath] stringByAppendingPathComponent:@"WALegacy Downloads"];
  [fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:NULL];
  NSString *dst = [dir stringByAppendingPathComponent:name]; int n = 1;
  while ([fm fileExistsAtPath:dst] && ![dst isEqualToString:src]) { dst = [dir stringByAppendingPathComponent:[NSString stringWithFormat:@"%@ (%d).%@", [name stringByDeletingPathExtension], n++, [name pathExtension]]]; }
  if (![dst isEqualToString:src] && ![fm copyItemAtPath:src toPath:dst error:NULL]) { [WAUI alert:WAT(@"Impossibile leggere il file.")]; return; }
  WAMessage *m = [WAMessage document:name mime:DocMimeFor(name) size:(double)(unsigned int)sz outgoing:YES];
  m.docFile = [@"WALegacy Downloads" stringByAppendingPathComponent:[dst lastPathComponent]];
  [self deliver:m];
}
- (void)sendContact {
  if (self.presentedViewController) return;
  ContactsViewController *c = [[ContactsViewController alloc] init];
  c.pickHandler = ^(NSDictionary *d) {
    NSString *nm = [d objectForKey:@"name"], *ph = [d objectForKey:@"phone"];
    if (![nm length] && ![ph length]) return;
    WAMessage *cm = [WAMessage contact:nm phone:ph outgoing:YES];
    cm.contactSaved = [NSNumber numberWithBool:YES];        // it comes from the address book
    [self deliver:cm];
  };
  [self presentViewController:[[UINavigationController alloc] initWithRootViewController:c] animated:YES completion:nil];
}

#pragma mark - voice notes (hold to record)

// Tap = recording panel (trash / timer / pause / "1" listen-once / send); hold = push-to-talk with slide-left-to-cancel.
static UIView *sPanel; static UILabel *sTimeLbl; static UIButton *sPauseBtn, *sOnceBtn; static NSTimer *sTick; static BOOL sOnce, sPausedRec;
static CGFloat sRecX = 0, sRecY = 0; static BOOL sRecCancel = NO, sLocked = NO;
static UIView *sHold, *sHoldDot, *sLockPill, *sHoldHintBox; static UILabel *sHoldTime, *sHoldHint; static NSTimeInterval sFadeDelay = 0; static UIImageView *sLockIcon; static CGRect sMicFrame;
static UIImage *RecIcon(int kind, CGFloat s, UIColor *col);
// iOS 7 theme: flat voice bar pieces
static UIImage *FlatFillImage(UIColor *fill, UIColor *border) {                // a flat pill that stretches to any button size
  CGFloat S = 34; UIGraphicsBeginImageContextWithOptions(CGSizeMake(S, S), NO, 0);
  UIBezierPath *p = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(0.5f, 0.5f, S - 1, S - 1) cornerRadius:(S - 1) / 2]; [fill setFill]; [p fill];
  if (border) { [border setStroke]; p.lineWidth = 0.5f; [p stroke]; }
  UIImage *im = [UIGraphicsGetImageFromCurrentImageContext() resizableImageWithCapInsets:UIEdgeInsetsMake(S / 2, S / 2, S / 2, S / 2)]; UIGraphicsEndImageContext();
  return im;
}
static UIButton *FlatPillButton(NSString *title, UIColor *fill, UIColor *titleCol, CGRect f) {
  UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom]; b.frame = f;
  [b setBackgroundImage:FlatFillImage(fill, nil) forState:UIControlStateNormal];
  [b setTitle:title forState:UIControlStateNormal]; [b setTitleColor:titleCol forState:UIControlStateNormal];
  b.titleLabel.font = [UIFont boldSystemFontOfSize:14]; b.contentEdgeInsets = UIEdgeInsetsMake(0, 8, 0, 8);
  return b;
}
static UIColor *RecPauseCol(void) { return [WAUI flatTheme] ? [WAUI flatBlue] : WA_RGB(70, 74, 84); }
static UIColor *RecRed(void) { return [WAUI flatTheme] ? WA_RGB(255, 59, 48) : WA_RGB(222, 38, 30); }

- (void)micTap {
  if (_rec) return;
  [self startRec];
  if (_rec) [self showRecPanel];
}

- (void)showRecPanel {
  sOnce = NO; sPausedRec = NO;
  CGFloat w = _bar.bounds.size.width, h = _bar.bounds.size.height;
  sPanel = [[UIView alloc] initWithFrame:_bar.bounds]; sPanel.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
  sPanel.backgroundColor = WA_RGB(214, 220, 230);
  if ([WAUI flatTheme]) {                                                       // iOS 7: flat bar, grey timer pill, red trash, blue pause, green send
    sPanel.backgroundColor = [WAUI flatBar]; sPanel.clipsToBounds = YES;
    UIView *top = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 2000, 0.5f)]; top.backgroundColor = [WAUI flatLine]; [sPanel addSubview:top];
    UIView *pill = [[UIView alloc] initWithFrame:CGRectMake(56, (h - 30) / 2, 88, 30)]; pill.backgroundColor = [WAUI flatField]; pill.layer.cornerRadius = 15; [sPanel addSubview:pill];
    UIButton *tr = FlatPillButton(@"", WA_RGB(255, 59, 48), [UIColor whiteColor], CGRectMake(8, (h - 34) / 2, 42, 34));
    [tr setImage:[WAUI trashIcon:20 color:[UIColor whiteColor]] forState:UIControlStateNormal];
    [tr addTarget:self action:@selector(recTrash) forControlEvents:UIControlEventTouchUpInside]; [sPanel addSubview:tr];
    UIView *dot = [[UIView alloc] initWithFrame:CGRectMake(69, h / 2 - 5, 10, 10)]; dot.layer.cornerRadius = 5; dot.backgroundColor = RecRed(); dot.tag = 77; [sPanel addSubview:dot];
    sTimeLbl = [[UILabel alloc] initWithFrame:CGRectMake(86, 0, 54, h)]; sTimeLbl.backgroundColor = [UIColor clearColor]; sTimeLbl.font = [UIFont boldSystemFontOfSize:16]; sTimeLbl.textColor = [WAUI flatText]; sTimeLbl.text = @"0:00"; [sPanel addSubview:sTimeLbl];
    sPauseBtn = FlatPillButton(WAT(@"Pausa"), [WAUI flatField], [WAUI flatBlue], CGRectMake(w - 154, (h - 34) / 2, 88, 34));
    sPauseBtn.titleLabel.font = [UIFont boldSystemFontOfSize:13]; sPauseBtn.contentEdgeInsets = UIEdgeInsetsMake(0, 4, 0, 4); sPauseBtn.titleEdgeInsets = UIEdgeInsetsMake(0, 5, 0, 0);
    [sPauseBtn setImage:RecIcon(2, 14, [WAUI flatBlue]) forState:UIControlStateNormal];
    sPauseBtn.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin; [sPauseBtn addTarget:self action:@selector(recPause) forControlEvents:UIControlEventTouchUpInside]; [sPanel addSubview:sPauseBtn];
    UIButton *sd = FlatPillButton(WAT(@"Invia"), WA_RGB(52, 199, 89), [UIColor whiteColor], CGRectMake(w - 62, (h - 34) / 2, 56, 34));
    sd.contentEdgeInsets = UIEdgeInsetsZero; sd.titleLabel.font = [UIFont boldSystemFontOfSize:15];
    sd.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin; [sd addTarget:self action:@selector(recSend) forControlEvents:UIControlEventTouchUpInside]; [sPanel addSubview:sd];
  } else {
  { CAGradientLayer *gl = [CAGradientLayer layer]; gl.frame = CGRectMake(0, 0, 2000, h); sPanel.clipsToBounds = YES; gl.colors = [NSArray arrayWithObjects:(id)[WA_RGB(246, 249, 253) CGColor], (id)[WA_RGB(196, 206, 220) CGColor], nil];
    [sPanel.layer addSublayer:gl];
    UIView *pill = [[UIView alloc] initWithFrame:CGRectMake(54, (h - 30) / 2, 88, 30)]; pill.backgroundColor = [UIColor colorWithWhite:1 alpha:0.75]; pill.layer.cornerRadius = 15;
    pill.layer.borderWidth = 1; pill.layer.borderColor = [WA_RGB(160, 170, 186) CGColor]; [sPanel addSubview:pill]; }
  UIButton *tr = [WAUI glossyButton:@"" top:WA_RGB(252, 214, 210) bottom:WA_RGB(226, 120, 112) border:WA_RGB(170, 70, 62) frame:CGRectMake(8, (h - 34) / 2, 42, 34)];
  [tr setImage:[WAUI trashIcon:22 color:[UIColor whiteColor]] forState:UIControlStateNormal];
  [tr addTarget:self action:@selector(recTrash) forControlEvents:UIControlEventTouchUpInside]; [sPanel addSubview:tr];
  UIView *dot = [[UIView alloc] initWithFrame:CGRectMake(67, h / 2 - 5, 10, 10)]; dot.layer.cornerRadius = 5; dot.backgroundColor = WA_RGB(214, 40, 32); dot.tag = 77; [sPanel addSubview:dot];
  sTimeLbl = [[UILabel alloc] initWithFrame:CGRectMake(84, 0, 54, h)]; sTimeLbl.backgroundColor = [UIColor clearColor]; sTimeLbl.font = [UIFont boldSystemFontOfSize:16]; sTimeLbl.textColor = WA_RGB(40, 44, 52); sTimeLbl.text = @"0:00"; [sPanel addSubview:sTimeLbl];
  sPauseBtn = [WAUI glossyButton:WAT(@"Pausa") top:WA_RGB(252, 252, 253) bottom:WA_RGB(214, 218, 224) border:WA_RGB(150, 156, 166) frame:CGRectMake(w - 154, (h - 34) / 2, 88, 34)];
  sPauseBtn.titleLabel.font = [UIFont boldSystemFontOfSize:13]; sPauseBtn.contentEdgeInsets = UIEdgeInsetsMake(0, 4, 0, 4); sPauseBtn.titleEdgeInsets = UIEdgeInsetsMake(0, 5, 0, 0); [sPauseBtn setImage:RecIcon(2, 14, WA_RGB(70, 74, 84)) forState:UIControlStateNormal]; [sPauseBtn setTitleColor:[UIColor blackColor] forState:UIControlStateNormal]; [sPauseBtn setTitleShadowColor:[UIColor whiteColor] forState:UIControlStateNormal];
  sPauseBtn.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin; [sPauseBtn addTarget:self action:@selector(recPause) forControlEvents:UIControlEventTouchUpInside]; [sPanel addSubview:sPauseBtn];
  UIButton *sd = [WAUI glossyButton:WAT(@"Invia") top:WA_RGB(150, 226, 130) bottom:WA_RGB(52, 168, 64) border:WA_RGB(30, 120, 40) frame:CGRectMake(w - 62, (h - 34) / 2, 56, 34)];
  sd.contentEdgeInsets = UIEdgeInsetsZero; sd.titleLabel.font = [UIFont boldSystemFontOfSize:15];
  sd.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin; [sd addTarget:self action:@selector(recSend) forControlEvents:UIControlEventTouchUpInside]; [sPanel addSubview:sd];
  }
  sPanel.alpha = 0; [_bar addSubview:sPanel];
  [UIView animateWithDuration:0.18 animations:^{ sPanel.alpha = 1; }];
  [sTick invalidate]; sTick = [NSTimer scheduledTimerWithTimeInterval:0.25 target:self selector:@selector(recTick) userInfo:nil repeats:YES];
}

- (void)hideRecPanel {
  [sTick invalidate]; sTick = nil;
  UIView *p = sPanel; sPanel = nil;
  if (p) [UIView animateWithDuration:0.18 delay:sFadeDelay options:UIViewAnimationOptionCurveEaseIn animations:^{ p.alpha = 0; } completion:^(BOOL f) { [p removeFromSuperview]; }];
}

- (void)recTick {
  if (!_rec) return;
  int s = (int)_rec.currentTime; NSString *t = [NSString stringWithFormat:@"%d:%02d", s / 60, s % 60];
  sTimeLbl.text = t; sHoldTime.text = t;
  CGFloat a = sPausedRec ? 0.3f : ((s * 4 + (int)(_rec.currentTime * 4)) % 2 ? 1.0f : 0.35f);
  UIView *dot = [sPanel viewWithTag:77]; dot.alpha = a;
}

- (void)recPause {
  if (!_rec) return;
  if (sPausedRec) { [_rec record]; sPausedRec = NO; [sPauseBtn setTitle:WAT(@"Pausa") forState:UIControlStateNormal]; [sPauseBtn setImage:RecIcon(2, 14, RecPauseCol()) forState:UIControlStateNormal]; }
  else { [_rec pause]; sPausedRec = YES; [sPauseBtn setTitle:WAT(@"Riprendi") forState:UIControlStateNormal]; [sPauseBtn setImage:RecIcon(3, 14, RecPauseCol()) forState:UIControlStateNormal]; }
}

- (void)recOnce {
  sOnce = !sOnce;
  [sOnceBtn setTitleColor:(sOnce ? WA_RGB(24, 140, 56) : [UIColor blackColor]) forState:UIControlStateNormal];
  sOnceBtn.layer.borderWidth = sOnce ? 2 : 0; sOnceBtn.layer.borderColor = [WA_RGB(24, 140, 56) CGColor];
  _field.placeholder = WAT(@"Message");
  AudioServicesPlaySystemSound(1104);
}

- (void)recSend { [self stopRec:YES]; }
- (void)recTrash { [self trashRecording]; }


// Small vector icons for the voice bar (all drawn here, nothing from the emoji font): 0 mic, 1 padlock, 2 pause bars, 3 play triangle.
static UIImage *RecIcon(int kind, CGFloat s, UIColor *col) {
  UIGraphicsBeginImageContextWithOptions(CGSizeMake(s, s), NO, 0);
  CGContextRef c = UIGraphicsGetCurrentContext();
  CGFloat u = s / 28.0f; [col setFill]; [col setStroke];
  if (kind == 0) {
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(10 * u, 2 * u, 8 * u, 15 * u) cornerRadius:4 * u] fill];
    UIBezierPath *a = [UIBezierPath bezierPathWithArcCenter:CGPointMake(14 * u, 12 * u) radius:7.5f * u startAngle:0 endAngle:(CGFloat)M_PI clockwise:YES]; a.lineWidth = 2 * u; [a stroke];
    [[UIBezierPath bezierPathWithRect:CGRectMake(13 * u, 19.5f * u, 2 * u, 4 * u)] fill];
    [[UIBezierPath bezierPathWithRect:CGRectMake(9 * u, 23.5f * u, 10 * u, 2 * u)] fill];
  } else if (kind == 1) {
    UIBezierPath *sh = [UIBezierPath bezierPath]; sh.lineWidth = 2.8f * u;
    [sh moveToPoint:CGPointMake(8.5f * u, 14 * u)]; [sh addLineToPoint:CGPointMake(8.5f * u, 11 * u)];
    [sh addArcWithCenter:CGPointMake(14 * u, 11 * u) radius:5.5f * u startAngle:(CGFloat)M_PI endAngle:(CGFloat)(2 * M_PI) clockwise:YES];
    [sh addLineToPoint:CGPointMake(19.5f * u, 14 * u)]; [sh stroke];
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(5 * u, 13.5f * u, 18 * u, 12 * u) cornerRadius:2.5f * u] fill];
    CGContextSetBlendMode(c, kCGBlendModeClear);
    CGContextFillEllipseInRect(c, CGRectMake(12.4f * u, 17 * u, 3.2f * u, 3.2f * u)); CGContextFillRect(c, CGRectMake(13.4f * u, 19 * u, 1.2f * u, 3.6f * u));
  } else if (kind == 2) {
    CGContextFillRect(c, CGRectMake(6 * u, 4 * u, 6 * u, 20 * u)); CGContextFillRect(c, CGRectMake(16 * u, 4 * u, 6 * u, 20 * u));
  } else {
    UIBezierPath *t = [UIBezierPath bezierPath]; [t moveToPoint:CGPointMake(7 * u, 3 * u)]; [t addLineToPoint:CGPointMake(7 * u, 25 * u)]; [t addLineToPoint:CGPointMake(23 * u, 14 * u)]; [t closePath]; [t fill];
  }
  UIImage *img = UIGraphicsGetImageFromCurrentImageContext(); UIGraphicsEndImageContext();
  return img;
}

// "Hold" state: a red dot and the timer on the left, "< Scorri per annullare" in the middle, the blue microphone on the right and a padlock above it (drag up to lock).
- (void)beginHoldUI {
  CGFloat w = _bar.bounds.size.width, h = _bar.bounds.size.height;
  sHold = [[UIView alloc] initWithFrame:_bar.bounds]; sHold.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
  sHold.userInteractionEnabled = NO; sHold.clipsToBounds = YES; sHold.backgroundColor = WA_RGB(214, 220, 230);
  CAGradientLayer *gl = [CAGradientLayer layer]; gl.frame = CGRectMake(0, 0, 2000, h);
  gl.colors = [NSArray arrayWithObjects:(id)[WA_RGB(246, 249, 253) CGColor], (id)[WA_RGB(196, 206, 220) CGColor], nil]; [sHold.layer addSublayer:gl];
  sHoldDot = [[UIView alloc] initWithFrame:CGRectMake(14, (h - 18) / 2, 18, 18)]; sHoldDot.layer.cornerRadius = 9; sHoldDot.backgroundColor = WA_RGB(222, 38, 30);
  sHoldDot.layer.borderWidth = 1; sHoldDot.layer.borderColor = [WA_RGB(150, 20, 16) CGColor];
  UIView *hl = [[UIView alloc] initWithFrame:CGRectMake(4, 2, 10, 6)]; hl.layer.cornerRadius = 3; hl.backgroundColor = [UIColor colorWithWhite:1 alpha:0.55f]; [sHoldDot addSubview:hl];
  [sHold addSubview:sHoldDot];
  sHoldTime = [[UILabel alloc] initWithFrame:CGRectMake(40, 0, 58, h)]; sHoldTime.backgroundColor = [UIColor clearColor]; sHoldTime.font = [UIFont boldSystemFontOfSize:19];
  sHoldTime.textColor = WA_RGB(44, 48, 56); sHoldTime.shadowColor = [UIColor whiteColor]; sHoldTime.shadowOffset = CGSizeMake(0, 1); sHoldTime.text = @"0:00"; [sHold addSubview:sHoldTime];
  sHoldHintBox = [[UIView alloc] initWithFrame:CGRectMake(104, 0, w - 56 - 8 - 104, h)]; sHoldHintBox.clipsToBounds = YES; sHoldHintBox.backgroundColor = [UIColor clearColor]; [sHold addSubview:sHoldHintBox];   // clipped: the hint can never slide over the timer
  sHoldHint = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, sHoldHintBox.bounds.size.width, h)]; sHoldHint.backgroundColor = [UIColor clearColor]; sHoldHint.font = [UIFont systemFontOfSize:17];
  sHoldHint.adjustsFontSizeToFitWidth = YES; sHoldHint.minimumScaleFactor = 0.7f; sHoldHint.textColor = WA_RGB(150, 157, 168); sHoldHint.shadowColor = [UIColor whiteColor]; sHoldHint.shadowOffset = CGSizeMake(0, 1);
  sHoldHint.text = [@"‹  " stringByAppendingString:WAT(@"Scorri per annullare")]; [sHoldHintBox addSubview:sHoldHint];
  if ([WAUI flatTheme]) {                                                      // iOS 7: flat bar, plain red dot, grey hint
    sHold.backgroundColor = [WAUI flatBar]; [gl removeFromSuperlayer];
    UIView *top = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 2000, 0.5f)]; top.backgroundColor = [WAUI flatLine]; [sHold addSubview:top];
    sHoldDot.backgroundColor = RecRed(); sHoldDot.layer.borderWidth = 0; [[sHoldDot.subviews lastObject] removeFromSuperview];
    sHoldTime.textColor = [WAUI flatText]; sHoldTime.shadowColor = nil; sHoldTime.shadowOffset = CGSizeZero;
    sHoldHint.textColor = [WAUI flatSub]; sHoldHint.shadowColor = nil; sHoldHint.shadowOffset = CGSizeZero;
  }
  sHold.alpha = 0; [_bar addSubview:sHold];
  { CABasicAnimation *bl = [CABasicAnimation animationWithKeyPath:@"opacity"];         // the red dot breathes smoothly
    bl.fromValue = [NSNumber numberWithFloat:1.0f]; bl.toValue = [NSNumber numberWithFloat:0.25f]; bl.duration = 0.6; bl.autoreverses = YES; bl.repeatCount = HUGE_VALF;
    bl.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut]; [sHoldDot.layer addAnimation:bl forKey:@"blink"]; }
  sHoldDot.transform = CGAffineTransformMakeTranslation(-16, 0); sHoldTime.transform = CGAffineTransformMakeTranslation(-16, 0); sHoldHintBox.transform = CGAffineTransformMakeTranslation(36, 0);
  { UIView *hv = sHold, *dv = sHoldDot, *tv = sHoldTime, *bv = sHoldHintBox;
    [UIView animateWithDuration:0.24 delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{ hv.alpha = 1; dv.transform = CGAffineTransformIdentity; tv.transform = CGAffineTransformIdentity; bv.transform = CGAffineTransformIdentity; } completion:nil]; }
  sMicFrame = _micBtn.frame;
  CGRect micTo = CGRectMake(w - 56, (h - 34) / 2, 48, 34);
  { UIButton *mb = _micBtn; [UIView animateWithDuration:0.2 delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{ mb.frame = micTo; } completion:nil]; }
  if ([WAUI flatTheme]) [_micBtn setBackgroundImage:FlatFillImage([WAUI flatBlue], nil) forState:UIControlStateNormal];
  else [_micBtn setBackgroundImage:[WAUI glossyButtonTop:WA_RGB(124, 178, 246) bottom:WA_RGB(34, 96, 208) border:WA_RGB(22, 62, 150)] forState:UIControlStateNormal];
  [_micBtn setImage:RecIcon(0, 24, [UIColor whiteColor]) forState:UIControlStateNormal];
  [_micBtn.layer removeAnimationForKey:@"rec"];
  [_bar bringSubviewToFront:_micBtn];
  // padlock pill above the microphone
  sLockPill = [[UIView alloc] initWithFrame:CGRectMake(_bar.frame.origin.x + w - 56 + 1, _bar.frame.origin.y - 60, 46, 54)];
  sLockPill.layer.cornerRadius = 12; sLockPill.layer.borderWidth = 1; sLockPill.layer.borderColor = [WA_RGB(8, 8, 10) CGColor]; sLockPill.clipsToBounds = NO;
  sLockPill.layer.shadowColor = [[UIColor blackColor] CGColor]; sLockPill.layer.shadowOpacity = 0.45f; sLockPill.layer.shadowRadius = 3; sLockPill.layer.shadowOffset = CGSizeMake(0, 2);
  CAGradientLayer *pg = [CAGradientLayer layer]; pg.frame = CGRectMake(0, 0, 46, 54); pg.cornerRadius = 12; pg.colors = [NSArray arrayWithObjects:(id)[WA_RGB(98, 100, 104) CGColor], (id)[WA_RGB(30, 30, 33) CGColor], (id)[WA_RGB(12, 12, 14) CGColor], nil];
  pg.locations = [NSArray arrayWithObjects:[NSNumber numberWithFloat:0], [NSNumber numberWithFloat:0.55f], [NSNumber numberWithFloat:1], nil]; [sLockPill.layer addSublayer:pg];
  UIView *ln = [[UIView alloc] initWithFrame:CGRectMake(6, 1, 34, 1)]; ln.backgroundColor = [UIColor colorWithWhite:1 alpha:0.28f]; [sLockPill addSubview:ln];
  sLockIcon = [[UIImageView alloc] initWithImage:RecIcon(1, 24, [UIColor whiteColor])]; sLockIcon.center = CGPointMake(23, 27); sLockIcon.alpha = 0.7f; [sLockPill addSubview:sLockIcon];
  if ([WAUI flatTheme]) {                                                      // iOS 7: a flat white (or dark) pill with a thin line and a soft shadow
    for (CALayer *ly in [sLockPill.layer.sublayers copy]) if ([ly isKindOfClass:[CAGradientLayer class]]) [ly removeFromSuperlayer];
    [[sLockPill.subviews objectAtIndex:0] removeFromSuperview];
    sLockPill.backgroundColor = [WAUI flatCell]; sLockPill.layer.borderColor = [[WAUI flatLine] CGColor]; sLockPill.layer.borderWidth = 0.5f; sLockPill.layer.cornerRadius = 23;
    sLockPill.layer.shadowOpacity = [WAUI darkTheme] ? 0.5f : 0.18f; sLockPill.layer.shadowRadius = 6; sLockPill.layer.shadowOffset = CGSizeMake(0, 2);
    sLockIcon.image = RecIcon(1, 24, [WAUI flatSub]);
  }
  { UIView *lp0 = sLockPill; CGRect lf = lp0.frame; lp0.alpha = 0; lp0.frame = CGRectOffset(lf, 0, 14); [self.view addSubview:lp0];
    [UIView animateWithDuration:0.22 delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{ lp0.alpha = 1; lp0.frame = lf; } completion:nil]; }
  [sTick invalidate]; sTick = [NSTimer scheduledTimerWithTimeInterval:0.25 target:self selector:@selector(recTick) userInfo:nil repeats:YES];
}

- (void)hideHoldUI {
  UIView *hv = sHold, *dv = sHoldDot; NSTimeInterval dl = sFadeDelay;
  sHold = nil; sHoldDot = nil; sHoldTime = nil; sHoldHint = nil; sHoldHintBox = nil;
  [dv.layer removeAnimationForKey:@"blink"];
  if (hv) [UIView animateWithDuration:0.2 delay:dl options:UIViewAnimationOptionCurveEaseIn animations:^{ hv.alpha = 0; } completion:^(BOOL f) { [hv removeFromSuperview]; }];
  UIView *lp = sLockPill; sLockPill = nil; sLockIcon = nil;
  if (lp) [UIView animateWithDuration:0.18 animations:^{ lp.alpha = 0; lp.frame = CGRectOffset(lp.frame, 0, 10); } completion:^(BOOL f) { [lp removeFromSuperview]; }];
  if (sMicFrame.size.width > 0) {
    UIButton *mb = _micBtn; CGRect mf = sMicFrame; sMicFrame = CGRectZero;
    [mb setBackgroundImage:[WAUI greyButtonImage] forState:UIControlStateNormal];
    [UIView animateWithDuration:0.2 delay:dl options:UIViewAnimationOptionCurveEaseInOut animations:^{
      mb.transform = CGAffineTransformIdentity; mb.bounds = CGRectMake(0, 0, mf.size.width, mf.size.height); mb.center = CGPointMake(CGRectGetMidX(mf), CGRectGetMidY(mf)); } completion:nil];
  }
}

// Hold to record; slide left to cancel (thrown into a little trash can); slide up onto the padlock to lock the recording hands-free (pause / send panel).
- (void)micHold:(UILongPressGestureRecognizer *)g {
  if (g.state == UIGestureRecognizerStateBegan) {
    CGPoint p = [g locationInView:_bar]; sRecX = p.x; sRecY = p.y; sRecCancel = NO; sLocked = NO;
    [self startRec];
    if (_rec) [self beginHoldUI];
  } else if (g.state == UIGestureRecognizerStateChanged) {
    if (!_rec || sLocked) return;
    CGPoint p = [g locationInView:_bar]; CGFloat dx = p.x - sRecX, dy = p.y - sRecY;
    if (dy < -55 && dx > -40) { sLocked = YES; AudioServicesPlaySystemSound(1105); [self hideHoldUI]; [self showRecPanel]; return; }
    BOOL c = dx < -60;
    if (c != sRecCancel) {
      sRecCancel = c; UILabel *hl = sHoldHint; NSString *tx = c ? WAT(@"Rilascia per eliminare") : [@"‹  " stringByAppendingString:WAT(@"Scorri per annullare")];
      UIColor *tc = c ? WA_RGB(255, 59, 48) : ([WAUI flatTheme] ? [WAUI flatSub] : WA_RGB(150, 157, 168));
      [UIView transitionWithView:hl duration:0.16 options:UIViewAnimationOptionTransitionCrossDissolve animations:^{ hl.text = tx; hl.textColor = tc; } completion:nil];
    }
    CGFloat shift = c ? 0 : MIN(0, MAX(-90, dx)); CGFloat bw = sHoldHintBox.bounds.size.width, bh = sHoldHintBox.bounds.size.height;
    sHoldHint.frame = CGRectMake(shift * 0.5f, 0, bw, bh);                      // inside the clipped box, so it fades away instead of running over the timer
    sHoldHint.alpha = c ? 1.0f : MAX(0.15f, 1.0f + dx / 100.0f);
    sLockIcon.alpha = MIN(1.0f, 0.7f + MAX(0, -dy) / 120.0f);
    _micBtn.transform = CGAffineTransformMakeTranslation(MIN(0, MAX(-90, dx)) * 0.3f, MIN(0, MAX(-60, dy)) * 0.3f);
  } else if (g.state == UIGestureRecognizerStateEnded) {
    if (sLocked) { sLocked = NO; return; }
    if (sRecCancel && _rec) [self trashRecording]; else [self stopRec:YES];
  } else if (g.state == UIGestureRecognizerStateCancelled || g.state == UIGestureRecognizerStateFailed) {
    if (sLocked) { sLocked = NO; return; }
    [self stopRec:NO];
  }
}

// little animation: the red dot turns into a can that pops up, shakes and drops; the bar stays up meanwhile and then fades out (no jump, nothing on top of the other buttons)
- (void)trashRecording {
  CGFloat bh = _bar.bounds.size.height;
  UIView *dotv = sHoldDot ? sHoldDot : [sPanel viewWithTag:77];
  CGPoint at = sHoldDot ? sHoldDot.center : CGPointMake(29, bh / 2);
  sFadeDelay = 0.5;
  [self stopRec:NO];
  if (dotv) { [dotv.layer removeAnimationForKey:@"blink"]; [UIView animateWithDuration:0.14 animations:^{ dotv.transform = CGAffineTransformMakeScale(0.1f, 0.1f); dotv.alpha = 0; }]; }
  UIImageView *h = [[UIImageView alloc] initWithImage:[WAUI trashIcon:30 color:([WAUI flatTheme] ? RecRed() : WA_RGB(70, 76, 88))]];
  h.center = at; [_bar addSubview:h];
  h.transform = CGAffineTransformMakeScale(0.2f, 0.2f); h.alpha = 0;
  [UIView animateWithDuration:0.18 delay:0.04 options:UIViewAnimationOptionCurveEaseOut animations:^{ h.alpha = 1; h.transform = CGAffineTransformMakeScale(1.15f, 1.15f); } completion:^(BOOL f1) {
    [UIView animateWithDuration:0.08 animations:^{ h.transform = CGAffineTransformMakeRotation(0.35f); } completion:^(BOOL f2) {
      [UIView animateWithDuration:0.08 animations:^{ h.transform = CGAffineTransformMakeRotation(-0.35f); } completion:^(BOOL f3) {
        [UIView animateWithDuration:0.26 delay:0 options:UIViewAnimationOptionCurveEaseIn animations:^{ h.transform = CGAffineTransformConcat(CGAffineTransformMakeScale(0.1f, 0.1f), CGAffineTransformMakeTranslation(0, 22)); h.alpha = 0; } completion:^(BOOL f4) { [h removeFromSuperview]; }];
      }];
    }];
  }];
}

- (void)startRec {
  if (_rec) return;
  [WAAudioView stopCurrent]; gWARecording = YES;
  AVAudioSession *s = [AVAudioSession sharedInstance];
  [s setCategory:AVAudioSessionCategoryPlayAndRecord error:nil];
  [s setActive:YES error:nil];
  if ([s respondsToSelector:@selector(overrideOutputAudioPort:error:)]) [s overrideOutputAudioPort:AVAudioSessionPortOverrideSpeaker error:nil];   // PlayAndRecord would send the beep to the earpiece
  _recPath = [[WASettings documentsPath] stringByAppendingPathComponent:[NSString stringWithFormat:@"vn_%.0f.wav", [[NSDate date] timeIntervalSince1970]]];
  NSDictionary *set = [NSDictionary dictionaryWithObjectsAndKeys:
    [NSNumber numberWithInt:kAudioFormatLinearPCM], AVFormatIDKey,
    [NSNumber numberWithFloat:16000.0], AVSampleRateKey,
    [NSNumber numberWithInt:1], AVNumberOfChannelsKey,
    [NSNumber numberWithInt:16], AVLinearPCMBitDepthKey,
    [NSNumber numberWithBool:NO], AVLinearPCMIsBigEndianKey,
    [NSNumber numberWithBool:NO], AVLinearPCMIsFloatKey, nil];
  AVAudioRecorder *r = [[AVAudioRecorder alloc] initWithURL:[NSURL fileURLWithPath:_recPath] settings:set error:nil];
  BOOL ok = NO, snd = [WASettings flag:@"inAppSounds" def:YES];
  if (r && snd && [r respondsToSelector:@selector(recordAtTime:)] && [r prepareToRecord]) {          // beep first, start recording just after it (the beep is not in the voice note)
    [WASounds playVoice:0]; ok = [r recordAtTime:r.deviceCurrentTime + 0.24];
  }
  if (r && !ok) { ok = [r record]; if (ok && snd) [WASounds playVoice:0]; }
  if (!r || !ok) { gWARecording = NO; [WAUI alert:WAT(@"Impossibile registrare (microfono non disponibile?).")]; return; }
  _rec = r; _recStart = [NSDate dateWithTimeIntervalSinceNow:(snd ? 0.24 : 0)];
  { AVAudioRecorder *rr = r; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (_rec == rr && ![rr isRecording] && !sPausedRec) [rr record]; }); }   // safety net if the timed start did not happen
  [_micBtn setImage:[WAUI micImageActive:YES] forState:UIControlStateNormal];
  CABasicAnimation *pulse = [CABasicAnimation animationWithKeyPath:@"opacity"];   // gentle pulse while recording
  pulse.fromValue = [NSNumber numberWithFloat:1.0]; pulse.toValue = [NSNumber numberWithFloat:0.35];
  pulse.duration = 0.6; pulse.autoreverses = YES; pulse.repeatCount = HUGE_VALF;
  pulse.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
  [_micBtn.layer addAnimation:pulse forKey:@"rec"];
  _field.placeholder = WAT(@"Registrazione... rilascia per inviare");
}

- (void)stopRec:(BOOL)send {
  if (!_rec) return;
  NSTimeInterval d = _rec.currentTime; if (d < 0.05) d = [[NSDate date] timeIntervalSinceDate:_recStart];
  BOOL once = sOnce; sOnce = NO; sPausedRec = NO; gWARecording = NO;
  [_rec stop];
  [self hideHoldUI];
  [self hideRecPanel]; sFadeDelay = 0;
  NSString *path = _recPath;
  _rec = nil;
  [_micBtn.layer removeAnimationForKey:@"rec"];
  [[AVAudioSession sharedInstance] setCategory:AVAudioSessionCategoryPlayback error:nil];
  [_micBtn setImage:[WAUI micImageActive:NO] forState:UIControlStateNormal];
  _field.placeholder = WAT(@"Message");
  [WASounds playVoice:(send && d >= 0.7) ? 1 : 2];
  if (send && d >= 0.7) {
    WAMessage *m = [[WAMessage alloc] init];
    m.kind = WAKindAudio; m.outgoing = YES; m.audioPath = path; m.duration = d; m.date = [NSDate date]; m.viewOnce = once;
    [self deliver:m];
  } else if (path) {
    [[NSFileManager defaultManager] removeItemAtPath:path error:nil];
  }
}

#pragma mark - message menu: Reply / Forward / Delete (long press)

static NSArray *Emojis(void) {
  return [NSArray arrayWithObjects:@"\U0001F44D", @"❤️", @"\U0001F602", @"\U0001F632", @"\U0001F622", @"\U0001F64F", nil];
}

- (void)longPress:(UILongPressGestureRecognizer *)g {
  if (g.state != UIGestureRecognizerStateBegan || _selMode) return;
  NSIndexPath *ip = [_table indexPathForRowAtPoint:[g locationInView:_table]];
  WAMessage *m = ip ? [self itemAtRow:ip.row] : nil;
  if (!m || m.kind == WAKindSystem || m.kind == WAKindDate) return;
  [_field resignFirstResponder];
  [self hidePopup];
  _target = m;
  UIActionSheet *s = [[UIActionSheet alloc] initWithTitle:nil delegate:self cancelButtonTitle:nil destructiveButtonTitle:WAT(@"Elimina") otherButtonTitles:nil];
  if (m.kind != WAKindUnsupported && m.kind != WAKindAlbum) {
    [s addButtonWithTitle:WAT(@"Reply")];
    [s addButtonWithTitle:WAT(@"Forward")];
    if (m.kind == WAKindText) [s addButtonWithTitle:WAT(@"Copy")];
    if (m.kind == WAKindImage && !m.sticker && ([m.videoPath length] || m.image)) [s addButtonWithTitle:WAT(@"Salva nella galleria")];
    [s addButtonWithTitle:WAT(@"React...")];
    [s addButtonWithTitle:m.starred ? WAT(@"Togli stella") : WAT(@"Stella")];
    if (m.kind == WAKindText && m.outgoing && [m.msgId length] && m.date && [[NSDate date] timeIntervalSinceDate:m.date] < 900 && [WAPairing live]) [s addButtonWithTitle:WAT(@"Modifica")];
    if ([LinksIn(m.text) count]) [s addButtonWithTitle:WAT(@"Apri link")];
    if (_chat.isGroup && m.outgoing) [s addButtonWithTitle:WAT(@"Info")];
  }
  if (m.kind != WAKindUnsupported) [s addButtonWithTitle:WAT(@"Seleziona")];
  s.cancelButtonIndex = [s addButtonWithTitle:WAT(@"Cancel")];
  s.tag = kSheetMessage;
  s.actionSheetStyle = UIActionSheetStyleBlackTranslucent;
  if (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad) [s showFromRect:[_table rectForRowAtIndexPath:ip] inView:_table animated:YES];
  else [s showInView:self.view];
}

// Saves a received/sent video or photo into the iPhone's Camera Roll.
- (void)saveToGallery:(WAMessage *)m {
  if ([m.videoPath length]) {
    if (![[NSFileManager defaultManager] fileExistsAtPath:m.videoPath]) { [WAUI alert:WAT(@"Video non disponibile.")]; return; }
    if (!UIVideoAtPathIsCompatibleWithSavedPhotosAlbum(m.videoPath)) { [WAUI alert:WAT(@"Questo video non pu\u00f2 essere salvato nella galleria.")]; return; }
    UISaveVideoAtPathToSavedPhotosAlbum(m.videoPath, self, @selector(savedItem:didFinishSavingWithError:contextInfo:), NULL);
    return;
  }
  UIImage *full = nil;
  if ([m.mediaFile length]) full = [UIImage imageWithContentsOfFile:[[WASettings documentsPath] stringByAppendingPathComponent:m.mediaFile]];
  if (!full) { [m ensureImage]; full = m.image; }
  if (full) UIImageWriteToSavedPhotosAlbum(full, self, @selector(savedItem:didFinishSavingWithError:contextInfo:), NULL);
}
- (void)savedItem:(id)item didFinishSavingWithError:(NSError *)e contextInfo:(void *)c {
  if (_saveTotal > 0) { if (e) _saveFail++; [self saveNext]; return; }       // part of a multiple save: one message at the end
  [WAUI alert:e ? WAT(@"Non salvato. Consenti l'accesso alle foto in Impostazioni \u2192 Privacy.") : WAT(@"Salvato nella galleria.")];
}

- (void)openLinksOf:(WAMessage *)m {
  NSArray *l = LinksIn(m.text);
  if (![l count]) return;
  if ([l count] == 1) { [WALinkOpener open:[l objectAtIndex:0]]; return; }
  _links = l;
  UIActionSheet *s = [[UIActionSheet alloc] initWithTitle:WAT(@"Apri link") delegate:self cancelButtonTitle:nil destructiveButtonTitle:nil otherButtonTitles:nil];
  for (NSURL *u in l) [s addButtonWithTitle:[[u absoluteString] length] > 40 ? [[[u absoluteString] substringToIndex:38] stringByAppendingString:@"\u2026"] : [u absoluteString]];
  s.cancelButtonIndex = [s addButtonWithTitle:WAT(@"Annulla")]; s.tag = kSheetLinks;
  if (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad) [s showFromRect:_bar.frame inView:self.view animated:YES]; else [s showInView:self.view];
}
- (void)showReactionsOf:(WAMessage *)m {
  if (self.presentedViewController || ![m.reactions count]) return;
  ReactionsViewController *r = [[ReactionsViewController alloc] initWithMessage:m];
  [self presentViewController:[[UINavigationController alloc] initWithRootViewController:r] animated:YES completion:nil];
}

- (void)messageMenuChose:(NSString *)title {
  WAMessage *m = _target;
  if (!m || !Owned(_chat, m)) { _target = nil; return; }
  if ([title isEqualToString:WAT(@"Seleziona")]) {
    _target = nil; [self enterSelectWith:m];
  } else if ([title isEqualToString:WAT(@"Elimina")]) {
    dispatch_async(dispatch_get_main_queue(), ^{ [self askDeleteScope:m]; });   // after the first sheet is gone
  } else if ([title isEqualToString:WAT(@"Reply")]) {
    _target = nil;
    [self startReply:m];
  } else if ([title isEqualToString:WAT(@"Forward")]) {
    _target = nil;
    dispatch_async(dispatch_get_main_queue(), ^{ [self forward:m]; });
  } else if ([title isEqualToString:WAT(@"Copy")]) {
    _target = nil;
    if ([m.text length]) [UIPasteboard generalPasteboard].string = m.text;
  } else if ([title isEqualToString:WAT(@"Salva nella galleria")]) {
    _target = nil; [self saveToGallery:m];
  } else if ([title isEqualToString:WAT(@"Apri link")]) {
    _target = nil; [self openLinksOf:m];
  } else if ([title isEqualToString:WAT(@"Reazioni")]) {
    _target = nil; [self showReactionsOf:m];
  } else if ([title isEqualToString:WAT(@"Info")]) {
    _target = nil;
    MessageInfoViewController *v = [[MessageInfoViewController alloc] initWithMessage:m];
    dispatch_async(dispatch_get_main_queue(), ^{ [self presentViewController:[[UINavigationController alloc] initWithRootViewController:v] animated:YES completion:nil]; });
  } else if ([title isEqualToString:WAT(@"Stella")] || [title isEqualToString:WAT(@"Togli stella")]) {
    _target = nil; m.starred = !m.starred;
    [[NSNotificationCenter defaultCenter] postNotificationName:WAStoreChanged object:_chat];
    [self showToast:m.starred ? WAT(@"\u2605 Messaggio con stella") : WAT(@"Stella tolta")];
  } else if ([title isEqualToString:WAT(@"Modifica")]) {
    _target = nil; _editTarget = m;
    dispatch_async(dispatch_get_main_queue(), ^{
      UIAlertView *a = [[UIAlertView alloc] initWithTitle:WAT(@"Modifica messaggio") message:nil delegate:self cancelButtonTitle:WAT(@"Annulla") otherButtonTitles:WAT(@"Salva"), nil];
      a.alertViewStyle = UIAlertViewStylePlainTextInput; a.tag = 7701; [a textFieldAtIndex:0].text = m.text; [a show];
    });
  } else if ([title isEqualToString:WAT(@"React...")]) {
    NSInteger idx = [_items indexOfObject:m];
    if (idx != NSNotFound) [self showReactionPopupForRow:idx];
  }
}

- (void)alertView:(UIAlertView *)a clickedButtonAtIndex:(NSInteger)i {
  if (a.tag == 7702) { if (i != a.cancelButtonIndex) [self doBlockUnknown]; return; }
  if (a.tag != 7701) return;
  WAMessage *m = _editTarget; _editTarget = nil;
  if (i == a.cancelButtonIndex || !m || !Owned(_chat, m)) return;
  NSString *t = [[a textFieldAtIndex:0].text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
  if (![t length] || [t isEqualToString:m.text]) return;
  NSString *gj = (_chat.isGroup && [_chat.groupJid length]) ? _chat.groupJid : nil;
  NSString *user = gj ? nil : ([_chat.phone length] ? _chat.phone : [WAPairing recipientUserForChatName:_chat.name]);
  if (![[WAPairing live] editMessageId:m.msgId text:t toUser:user group:gj]) { [WAUI alert:WAT(@"Non connesso: modifica non inviata.")]; return; }
  m.text = t; m.edited = YES;
  [[NSNotificationCenter defaultCenter] postNotificationName:WAStoreChanged object:_chat];
}

// Second step of "Elimina": for me (local only) or for everyone (own messages only, like WhatsApp).
- (void)askDeleteScope:(WAMessage *)m {
  if (!Owned(_chat, m)) { _target = nil; return; }
  _target = m;
  UIActionSheet *d = [[UIActionSheet alloc] initWithTitle:WAT(@"Eliminare il messaggio?") delegate:self cancelButtonTitle:nil destructiveButtonTitle:nil otherButtonTitles:nil];
  [d addButtonWithTitle:WAT(@"Elimina per me")];
  if (m.outgoing) [d addButtonWithTitle:WAT(@"Elimina per tutti")];
  d.cancelButtonIndex = [d addButtonWithTitle:WAT(@"Annulla")];
  d.tag = kSheetDelete;
  d.actionSheetStyle = UIActionSheetStyleBlackTranslucent;
  if (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad) [d showFromRect:_bar.frame inView:self.view animated:YES];
  else [d showInView:self.view];
}

- (void)deleteChose:(NSString *)title {
  WAMessage *m = _target; _target = nil;
  if (!m || !Owned(_chat, m)) return;
  if (m.kind == WAKindAlbum) {                                 // every photo/video of the album
    for (WAMessage *it in [m.albumItems copy]) {
      if ([title isEqualToString:WAT(@"Elimina per tutti")] && [it.msgId length]) {
        NSString *gj = (_chat.isGroup && [_chat.groupJid length]) ? _chat.groupJid : nil;
        NSString *user = gj ? nil : ([_chat.phone length] ? _chat.phone : [WAPairing recipientUserForChatName:_chat.name]);
        [[WAPairing live] revokeMessageId:it.msgId toUser:user group:gj];
        [[WAStore shared] revokeMessage:it inChat:_chat];
      } else [[WAStore shared] removeMessage:it fromChat:_chat];
    }
    return;
  }
  if ([title isEqualToString:WAT(@"Elimina per tutti")]) {
    if ([m.msgId length]) {                                    // tell WhatsApp (and the other person) to delete it
      NSString *gj = (_chat.isGroup && [_chat.groupJid length]) ? _chat.groupJid : nil;
      NSString *user = gj ? nil : ([_chat.phone length] ? _chat.phone : [WAPairing recipientUserForChatName:_chat.name]);
      [[WAPairing live] revokeMessageId:m.msgId toUser:user group:gj];
    }
    [[WAStore shared] revokeMessage:m inChat:_chat];
    [self toast:WAT(@"Messaggio eliminato per tutti")];
  } else {
    [[WAStore shared] removeMessage:m fromChat:_chat];
  }
}

- (void)toast:(NSString *)text {
  UILabel *t = [[UILabel alloc] init];
  t.text = text; t.font = [UIFont boldSystemFontOfSize:14]; t.textColor = [UIColor whiteColor]; t.textAlignment = NSTextAlignmentCenter;
  t.backgroundColor = [UIColor colorWithRed:0.1 green:0.12 blue:0.16 alpha:0.88];
  t.layer.cornerRadius = 8; t.clipsToBounds = YES; t.numberOfLines = 2;
  CGFloat w = MIN(self.view.bounds.size.width - 40, 260);
  t.frame = CGRectMake((self.view.bounds.size.width - w) / 2, self.view.bounds.size.height - kBarH - _kbOver - 70, w, 40);
  t.alpha = 0;
  [self.view addSubview:t];
  [UIView animateWithDuration:0.2 animations:^{ t.alpha = 1; } completion:^(BOOL f) {
    [UIView animateWithDuration:0.4 delay:1.6 options:0 animations:^{ t.alpha = 0; } completion:^(BOOL f2) { [t removeFromSuperview]; }];
  }];
}

- (void)forward:(WAMessage *)m {
  if (self.presentedViewController) return;
  WAChatPickerViewController *p = [[WAChatPickerViewController alloc] init];
  p.chatHandler = ^(WAChat *dest) {
    dest.archived = NO;
    [[WAConnection shared] sendMessage:[self forwardCopyOf:m] inChat:dest];
  };
  [self presentViewController:[[UINavigationController alloc] initWithRootViewController:p] animated:YES completion:nil];
}

- (WAMessage *)forwardCopyOf:(WAMessage *)m {
  WAMessage *cp = [[WAMessage alloc] init];
  [m ensureImage]; cp.kind = m.kind; cp.text = m.text; cp.image = m.image; cp.audioPath = m.audioPath;
  cp.audioTitle = m.audioTitle; cp.audioArtist = m.audioArtist; cp.audioAlbum = m.audioAlbum; cp.duration = m.duration;
  cp.latitude = m.latitude; cp.longitude = m.longitude;
  cp.videoPath = m.videoPath; cp.contactName = m.contactName; cp.contactPhone = m.contactPhone; cp.contactSaved = m.contactSaved;
  cp.docName = m.docName; cp.docMime = m.docMime; cp.docFile = m.docFile; cp.docSize = m.docSize;
  cp.outgoing = YES; cp.date = [NSDate date]; cp.forwarded = YES;
  return cp;
}

#pragma mark - multiple selection (long press > Seleziona)

static BOOL CanSaveMsg(WAMessage *m) { return m.kind == WAKindImage && !m.sticker && ([m.videoPath length] || m.image || [m.mediaFile length]); }
static BOOL CanForwardMsg(WAMessage *m) { return m.kind != WAKindUnsupported && m.kind != WAKindSystem && m.kind != WAKindDate; }

// the selected messages in chat order, albums opened up into their photos
- (NSArray *)selectedMessages {
  NSMutableArray *out = [NSMutableArray array];
  for (WAMessage *it in _items) {
    if (![_sel containsObject:it]) continue;
    if (it.kind == WAKindAlbum) [out addObjectsFromArray:it.albumItems]; else [out addObject:it];
  }
  return out;
}

- (void)enterSelectWith:(WAMessage *)m {
  if (_selMode) return;
  _selMode = YES; _sel = [NSMutableArray arrayWithObject:m];
  [_field resignFirstResponder];
  _selBar = [[UIToolbar alloc] initWithFrame:_bar.frame];
  _selBar.barStyle = UIBarStyleBlackOpaque;
  _selBar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
  _selCount = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 34, 24)];
  _selCount.backgroundColor = [UIColor clearColor]; _selCount.textColor = [UIColor whiteColor]; _selCount.textAlignment = NSTextAlignmentCenter;
  _selCount.font = [UIFont boldSystemFontOfSize:16];
  [self.view addSubview:_selBar];
  [self refreshSelect];
  [_table reloadData];
}

- (void)exitSelect {
  if (!_selMode) return;
  _selMode = NO; _sel = nil;
  [_selBar removeFromSuperview]; _selBar = nil; _selCount = nil;
  [_table reloadData];
}

- (void)toggleSelect:(WAMessage *)m {
  if ([_sel containsObject:m]) [_sel removeObject:m]; else [_sel addObject:m];
  if (![_sel count]) { [self exitSelect]; return; }
  [self refreshSelect];
  [_table reloadData];
}

- (void)refreshSelect {
  NSArray *msgs = [self selectedMessages];
  BOOL anySave = NO, anyFwd = NO, allStar = [msgs count] > 0;
  for (WAMessage *x in msgs) { if (CanSaveMsg(x)) anySave = YES; if (CanForwardMsg(x)) anyFwd = YES; if (!x.starred) allStar = NO; }
  _selCount.text = [NSString stringWithFormat:@"%d", (int)[msgs count]];
  UIBarButtonItem *cancel = [[UIBarButtonItem alloc] initWithTitle:WAT(@"Annulla") style:UIBarButtonItemStyleBordered target:self action:@selector(exitSelect)];
  UIBarButtonItem *flex = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace target:nil action:nil];
  UIBarButtonItem *flex2 = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace target:nil action:nil];
  UIBarButtonItem *cnt = [[UIBarButtonItem alloc] initWithCustomView:_selCount];
  UIBarButtonItem *save = [[UIBarButtonItem alloc] initWithTitle:WAT(@"Salva") style:UIBarButtonItemStyleBordered target:self action:@selector(selSave)];
  save.enabled = anySave;
  UIBarButtonItem *fwd = [[UIBarButtonItem alloc] initWithTitle:WAT(@"Inoltra") style:UIBarButtonItemStyleBordered target:self action:@selector(selForward)];
  fwd.enabled = anyFwd;
  UIBarButtonItem *star = [[UIBarButtonItem alloc] initWithTitle:allStar ? @"\u2606" : @"\u2605" style:UIBarButtonItemStyleBordered target:self action:@selector(selStar)];
  [_selBar setItems:[NSArray arrayWithObjects:cancel, flex, cnt, flex2, save, fwd, star, nil] animated:NO];
}

- (void)selStar {
  NSArray *msgs = [self selectedMessages]; if (![msgs count]) return;
  BOOL allStar = YES; for (WAMessage *x in msgs) if (!x.starred) allStar = NO;
  for (WAMessage *x in msgs) x.starred = !allStar;
  [[NSNotificationCenter defaultCenter] postNotificationName:WAStoreChanged object:_chat];
  [self exitSelect];
  [self showToast:allStar ? WAT(@"Stella tolta") : WAT(@"\u2605 Messaggio con stella")];
}

- (void)selForward {
  NSMutableArray *msgs = [NSMutableArray array];
  for (WAMessage *x in [self selectedMessages]) if (CanForwardMsg(x)) [msgs addObject:x];
  if (![msgs count] || self.presentedViewController) return;
  WAChatPickerViewController *p = [[WAChatPickerViewController alloc] init];
  p.chatHandler = ^(WAChat *dest) {
    dest.archived = NO;
    [self exitSelect];
    NSUInteger i;
    for (i = 0; i < [msgs count]; i++) {
      WAMessage *cp = [self forwardCopyOf:[msgs objectAtIndex:i]];
      if (i == 0) { [[WAConnection shared] sendMessage:cp inChat:dest]; continue; }
      dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)i * 400 * (int64_t)NSEC_PER_MSEC), dispatch_get_main_queue(), ^{      // one after the other, in order
        [[WAConnection shared] sendMessage:cp inChat:dest];
      });
    }
  };
  [self presentViewController:[[UINavigationController alloc] initWithRootViewController:p] animated:YES completion:nil];
}

- (void)selSave {
  NSMutableArray *q = [NSMutableArray array];
  for (WAMessage *x in [self selectedMessages]) if (CanSaveMsg(x)) [q addObject:x];
  if (![q count]) return;
  _saveQueue = q; _saveTotal = [q count]; _saveFail = 0;
  [self exitSelect];
  [self saveNext];
}

// one item at a time (so a 512 MB device never holds many full-size photos at once); the result comes back in savedItem:
- (void)saveNext {
  while ([_saveQueue count]) {
    WAMessage *m = [_saveQueue objectAtIndex:0]; [_saveQueue removeObjectAtIndex:0];
    if ([m.videoPath length]) {
      if ([[NSFileManager defaultManager] fileExistsAtPath:m.videoPath] && UIVideoAtPathIsCompatibleWithSavedPhotosAlbum(m.videoPath)) {
        UISaveVideoAtPathToSavedPhotosAlbum(m.videoPath, self, @selector(savedItem:didFinishSavingWithError:contextInfo:), NULL); return;
      }
    } else {
      UIImage *full = nil;
      if ([m.mediaFile length]) full = [UIImage imageWithContentsOfFile:[[WASettings documentsPath] stringByAppendingPathComponent:m.mediaFile]];
      if (!full) { [m ensureImage]; full = m.image; }
      if (full) { UIImageWriteToSavedPhotosAlbum(full, self, @selector(savedItem:didFinishSavingWithError:contextInfo:), NULL); return; }
    }
    _saveFail++;
  }
  NSInteger ok = _saveTotal - _saveFail, tot = _saveTotal;
  _saveTotal = 0; _saveQueue = nil;
  if (_saveFail == 0) [WAUI alert:[NSString stringWithFormat:WAT(@"Salvati %d elementi nella galleria."), (int)ok]];
  else if (ok == 0) [WAUI alert:WAT(@"Non salvato. Consenti l'accesso alle foto in Impostazioni \u2192 Privacy.")];
  else [WAUI alert:[NSString stringWithFormat:WAT(@"Salvati %d su %d. Controlla l'accesso alle foto in Impostazioni \u2192 Privacy."), (int)ok, (int)tot]];
}

#pragma mark - reactions (double-tap or long press > React... = quick bar with "+")

- (void)doubleTap:(UITapGestureRecognizer *)g {
  if (g.state != UIGestureRecognizerStateRecognized || _selMode) return;
  [NSObject cancelPreviousPerformRequestsWithTarget:self];
  CGPoint p = [g locationInView:_table];
  NSIndexPath *ip = [_table indexPathForRowAtPoint:p];
  WAMessage *m = ip ? [self itemAtRow:ip.row] : nil;
  if (!m || m.kind == WAKindSystem || m.kind == WAKindDate || m.kind == WAKindUnsupported) return;
  [self showReactionPopupForRow:ip.row];                         // double tap: the quick reactions bar (with "+" for any emoji)
}

// Toggles the user's reaction. Returns YES if a reaction was added.
- (BOOL)setReaction:(NSString *)e onMessage:(WAMessage *)m {
  NSMutableArray *keep = [NSMutableArray array];
  NSString *had = nil;
  for (NSDictionary *r in m.reactions) {
    if ([[r objectForKey:@"who"] isEqualToString:WAT(@"You")]) had = [r objectForKey:@"emoji"]; else [keep addObject:r];
  }
  BOOL adding = (!had || ![had isEqualToString:e]);
  if (adding) [keep addObject:[NSDictionary dictionaryWithObjectsAndKeys:WAT(@"You"), @"who", e, @"emoji", nil]];
  m.reactions = keep;
  if (![m.msgId length]) [WAPairing appendLog:@"reazione: questo messaggio non ha un ID, non posso inviarla (solo locale)"];
  if ([m.msgId length]) {                                                 // tell the other side
    NSString *gj = (_chat.isGroup && [_chat.groupJid length]) ? _chat.groupJid : nil;
    NSString *user = gj ? nil : ([_chat.phone length] ? _chat.phone : [WAPairing recipientUserForChatName:_chat.name]);
    [[WAPairing live] sendReaction:(adding ? e : @"") toMessageId:m.msgId fromMe:m.outgoing participant:m.senderPhone toUser:user group:gj];
  }
  NSInteger idx = [_items indexOfObject:m];
  if (idx != NSNotFound && idx < [_table numberOfRowsInSection:0]) {            // reload just this row, no flicker
    CGPoint keepOff = _table.contentOffset;
    [_table reloadRowsAtIndexPaths:[NSArray arrayWithObject:[NSIndexPath indexPathForRow:idx inSection:0]] withRowAnimation:UITableViewRowAnimationNone];
    if (_table.contentOffset.y != keepOff.y) [_table setContentOffset:keepOff animated:NO];     // iOS 6 may jump after a row changes height
  }
  return adding;
}

- (void)floatEmoji:(NSString *)e from:(CGPoint)c {
  UILabel *fl = [[UILabel alloc] initWithFrame:CGRectMake(c.x - 25, c.y - 25, 50, 50)];
  fl.text = e; fl.font = [UIFont systemFontOfSize:34]; fl.textAlignment = NSTextAlignmentCenter;
  fl.backgroundColor = [UIColor clearColor];
  fl.transform = CGAffineTransformMakeScale(0.3, 0.3);
  [self.view addSubview:fl];
  [UIView animateWithDuration:0.18 animations:^{ fl.transform = CGAffineTransformMakeScale(1.3, 1.3); } completion:^(BOOL f) {
    [UIView animateWithDuration:0.6 delay:0.1 options:UIViewAnimationOptionCurveEaseIn animations:^{
      fl.transform = CGAffineTransformConcat(CGAffineTransformMakeScale(1.8, 1.8), CGAffineTransformMakeTranslation(0, -60));
      fl.alpha = 0;
    } completion:^(BOOL f2) { [fl removeFromSuperview]; }];
  }];
}

- (void)showReactionPopupForRow:(NSInteger)row {
  WAMessage *m = [self itemAtRow:row];
  if (!m) return;
  [self hidePopup];
  _target = m;
  CGRect r = [self.view convertRect:[_table rectForRowAtIndexPath:[NSIndexPath indexPathForRow:row inSection:0]] fromView:_table];
  _overlay = [[UIControl alloc] initWithFrame:self.view.bounds];
  _overlay.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
  [_overlay addTarget:self action:@selector(hidePopup) forControlEvents:UIControlEventTouchDown];
  [self.view addSubview:_overlay];
  CGFloat pw = 7 * 40 + 16, ph = 52;
  CGFloat y = r.origin.y - ph; if (y < 4) y = r.origin.y + r.size.height;
  CGFloat x = m.outgoing ? self.view.bounds.size.width - pw - 10 : 10;
  _popup = [[UIView alloc] initWithFrame:CGRectMake(MAX(4, x), y, pw, ph)];
  _popup.backgroundColor = WA_RGB(39, 73, 124);
  _popup.layer.cornerRadius = 26; _popup.layer.borderWidth = 2; _popup.layer.borderColor = [WA_RGB(232, 237, 245) CGColor];
  NSArray *em = Emojis();
  for (int i = 0; i < 6; i++) {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
    b.frame = CGRectMake(8 + i * 40, 6, 40, 40); b.tag = i;
    b.titleLabel.font = [UIFont systemFontOfSize:26];
    [b setTitle:[em objectAtIndex:i] forState:UIControlStateNormal];
    [b addTarget:self action:@selector(react:) forControlEvents:UIControlEventTouchUpInside];
    [_popup addSubview:b];
  }
  { UIButton *pb = [UIButton buttonWithType:UIButtonTypeCustom];                 // "+": pick any emoji
    pb.frame = CGRectMake(8 + 6 * 40 + 4, 10, 32, 32); pb.tag = 100; pb.layer.cornerRadius = 16; pb.backgroundColor = [UIColor colorWithWhite:1 alpha:0.22];
    pb.layer.borderWidth = 1; pb.layer.borderColor = [[UIColor colorWithWhite:1 alpha:0.6] CGColor];
    [pb setTitle:@"+" forState:UIControlStateNormal]; pb.titleLabel.font = [UIFont boldSystemFontOfSize:24]; pb.titleEdgeInsets = UIEdgeInsetsMake(-2, 0, 0, 0);
    [pb setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [pb addTarget:self action:@selector(reactPlus) forControlEvents:UIControlEventTouchUpInside];
    [_popup addSubview:pb]; }
  [self.view addSubview:_popup];
  _popup.alpha = 0;
  _popup.transform = CGAffineTransformMakeScale(0.4, 0.4);
  UIView *pp = _popup;
  [UIView animateWithDuration:0.16 delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{
    pp.alpha = 1; pp.transform = CGAffineTransformMakeScale(1.1, 1.1);
  } completion:^(BOOL f) {
    [UIView animateWithDuration:0.1 animations:^{ pp.transform = CGAffineTransformIdentity; }];
  }];
}

- (void)hidePopup {
  [_popup removeFromSuperview]; _popup = nil;
  [_overlay removeFromSuperview]; _overlay = nil;
  [self closeReactPicker];
}

// "+" on the reactions bar: the same emoji keyboard as the text field, shown at the bottom, and the picked emoji becomes the reaction.
- (void)reactPlus {
  if (!_target || _reactDim) return;
  [_popup removeFromSuperview]; _popup = nil; [_overlay removeFromSuperview]; _overlay = nil;
  _reactDim = [[UIControl alloc] initWithFrame:self.view.bounds];
  _reactDim.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight; _reactDim.backgroundColor = [UIColor colorWithWhite:0 alpha:0.35];
  [_reactDim addTarget:self action:@selector(closeReactPicker) forControlEvents:UIControlEventTouchDown];
  [self.view addSubview:_reactDim];
  _reactPanel = [[WAEmojiPanel alloc] initWithWidth:self.view.bounds.size.width]; _reactPanel.delegate = (id<WAEmojiPanelDelegate>)self;
  CGFloat ph = _reactPanel.frame.size.height, H = self.view.bounds.size.height;
  _reactPanel.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleTopMargin;
  _reactPanel.frame = CGRectMake(0, H, self.view.bounds.size.width, ph);
  [self.view addSubview:_reactPanel];
  WAEmojiPanel *rp = _reactPanel;
  [UIView animateWithDuration:0.22 animations:^{ rp.frame = CGRectMake(0, H - ph, rp.frame.size.width, ph); }];
}
- (void)closeReactPicker {
  [_reactPanel removeFromSuperview]; _reactPanel = nil;
  [_reactDim removeFromSuperview]; _reactDim = nil;
}

- (void)react:(UIButton *)b {
  NSArray *em = Emojis();
  WAMessage *m = _target;
  if (!m || b.tag < 0 || b.tag >= (NSInteger)[em count]) { [self hidePopup]; return; }
  NSString *e = [em objectAtIndex:b.tag];
  CGPoint c = [self.view convertPoint:b.center fromView:b.superview];
  BOOL added = [self setReaction:e onMessage:m];
  [self hidePopup];
  _target = nil;
  if (added) [self floatEmoji:e from:c];
}
@end
