// Copyright (c) 2026 AndyOldTech (andygeeked). All Rights Reserved.
#import <MediaPlayer/MediaPlayer.h>
#import <AddressBook/AddressBook.h>
#import <AddressBookUI/AddressBookUI.h>
#import "ExtraViewControllers.h"
#import "WAIcons.h"
#import <QuartzCore/QuartzCore.h>
#import "WAUI.h"
#import <CommonCrypto/CommonDigest.h>
#import "MediaViewControllers.h"
#import "ListViewControllers.h"
#import "WAMedia.h"
#import "WAPairing.h"
#import "WASignal.h"
#import "AppDelegate.h"

#pragma mark - Contact info

@interface ContactInfoViewController () <UIActionSheetDelegate, UIImagePickerControllerDelegate, UINavigationControllerDelegate, UIAlertViewDelegate, ABNewPersonViewControllerDelegate> {
  UIPopoverController *_pop;
}
@end

#import <objc/runtime.h>
static char kWAStThumbKey;
static UIImage *WAStatusThumb(UIImage *im) {
  const CGFloat S = 44;
  if (!im) return [WAUI avatarForName:@"?" size:S];
  UIImage *t = objc_getAssociatedObject(im, &kWAStThumbKey); if (t) return t;
  UIGraphicsBeginImageContextWithOptions(CGSizeMake(S, S), NO, [UIScreen mainScreen].scale);
  CGSize is = im.size; CGFloat sc = MAX(S / MAX(is.width, 1), S / MAX(is.height, 1));       // aspect-fill, centred crop
  [im drawInRect:CGRectMake((S - is.width * sc) / 2, (S - is.height * sc) / 2, is.width * sc, is.height * sc)];
  t = UIGraphicsGetImageFromCurrentImageContext(); UIGraphicsEndImageContext();
  if (t) objc_setAssociatedObject(im, &kWAStThumbKey, t, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
  return t ? t : im;
}
// ---- calls: stand-in until WhatsApp calls are supported ------------------------------------------------------------
@interface WACallOffer : NSObject <UIAlertViewDelegate> { NSURL *_url; }
- (id)initWithURL:(NSURL *)u;
@end
static WACallOffer *sCallOffer;                          // keeps the alert delegate alive while the alert is on screen
@implementation WACallOffer
- (id)initWithURL:(NSURL *)u { self = [super init]; if (self) _url = u; return self; }
- (void)alertView:(UIAlertView *)av clickedButtonAtIndex:(NSInteger)i {
  if (i != av.cancelButtonIndex && _url) [[UIApplication sharedApplication] openURL:_url];
}
@end

// Number to dial: the WhatsApp number of the chat (international), else the address-book number saved under the same name. nil for groups.
static NSString *WADialNumber(WAChat *c) {
  if (!c || c.isGroup) return nil;
  NSMutableString *d = [NSMutableString string]; NSString *p = c.phone;
  for (NSUInteger i = 0; i < [p length]; i++) { unichar ch = [p characterAtIndex:i]; if (ch >= '0' && ch <= '9') [d appendFormat:@"%C", ch]; }
  if ([d length] >= 7) return [@"+" stringByAppendingString:d];
  for (NSDictionary *e in [WAContacts cached]) {
    if (![[e objectForKey:@"name"] isEqualToString:c.name]) continue;
    NSString *q = [e objectForKey:@"phone"]; NSMutableString *r = [NSMutableString string];
    for (NSUInteger i = 0; i < [q length]; i++) { unichar ch = [q characterAtIndex:i]; if ((ch >= '0' && ch <= '9') || (ch == '+' && ![r length])) [r appendFormat:@"%C", ch]; }
    if ([r length] >= 7) return r;
  }
  return nil;
}

void WAOfferSystemCall(WAChat *chat, BOOL video) {
  NSString *num = WADialNumber(chat);
  NSURL *url = [num length] ? [NSURL URLWithString:[(video ? @"facetime://" : @"tel:") stringByAppendingString:num]] : nil;
  if (!url || ![[UIApplication sharedApplication] canOpenURL:url]) {                 // group, no number, or no Phone / FaceTime app on this device
    [WAUI alert:WAT(@"Le chiamate vocali e video non sono ancora supportate: rispondi o chiama dal telefono.")];
    return;
  }
  NSString *fmt = video ? WAT(@"Le videochiamate WhatsApp non sono ancora supportate. Vuoi provare con FaceTime a %@? Funziona solo se anche l'altra persona usa FaceTime.")
                        : WAT(@"Le chiamate WhatsApp non sono ancora supportate. Vuoi fare una normale chiamata telefonica a %@?");
  sCallOffer = [[WACallOffer alloc] initWithURL:url];
  UIAlertView *a = [[UIAlertView alloc] initWithTitle:WAT(@"Chiamate WhatsApp non supportate") message:[NSString stringWithFormat:fmt, num]
                                             delegate:sCallOffer cancelButtonTitle:WAT(@"Annulla") otherButtonTitles:WAT(@"Chiama"), nil];
  [a show];
}

@implementation ContactInfoViewController {
  WAChat *_chat;
}

- (id)initWithChat:(WAChat *)chat {
  self = [super initWithStyle:UITableViewStyleGrouped];
  if (self) { _chat = chat; self.title = chat.isGroup ? WAT(@"Info gruppo") : WAT(@"Info contatto"); self.hidesBottomBarWhenPushed = YES; }
  return self;
}

- (NSString *)phoneDigits {
  NSMutableString *d = [NSMutableString string]; NSString *p = _chat.phone;
  if (![p length]) p = [WAPairing recipientUserForChatName:_chat.name];
  for (NSUInteger i = 0; i < [p length]; i++) { unichar ch = [p characterAtIndex:i]; if (ch >= '0' && ch <= '9') [d appendFormat:@"%C", ch]; }
  return d;
}
- (void)writeTapped {
  WAChat *dest = [_chat.phone length] ? [[WAStore shared] chatForPhone:_chat.phone create:NO] : _chat;      // already have a chat: continue there
  if (!dest) { dest = [[WAStore shared] chatForPhone:_chat.phone create:YES]; dest.hiddenUntilMessage = YES; }    // new: it shows in the list only after the first message
  if (!dest) dest = _chat;
  dest.archived = NO;
  [(AppDelegate *)[UIApplication sharedApplication].delegate pushChat:dest];
}
- (void)notifySwitch:(UISwitch *)sw { [WAPairing setNotifyOnline:sw.on forPhone:[self phoneDigits]]; }
- (void)aboutChanged { [self.tableView reloadData]; }
- (NSString *)phone {
  if ([_chat.phone length]) return [@"+" stringByAppendingString:_chat.phone];
  for (NSDictionary *d in [WAContacts cached]) if ([[d objectForKey:@"name"] isEqualToString:_chat.name]) return [d objectForKey:@"phone"];
  return @"";
}

- (UIButton *)actionButton:(NSString *)title icon:(int)icon frame:(CGRect)f action:(SEL)sel {
  UIButton *b;
  if ([WAUI flatTheme]) {                                                  // iOS 7: flat rounded button, blue text, no gloss
    b = [UIButton buttonWithType:UIButtonTypeCustom]; b.frame = f;
    b.backgroundColor = [WAUI flatCell]; b.layer.cornerRadius = 9; b.layer.borderWidth = 0.5f; b.layer.borderColor = [[WAUI flatLine] CGColor];
    [b setTitle:title forState:UIControlStateNormal]; [b setTitleColor:[WAUI flatBlue] forState:UIControlStateNormal];
    [b setTitleColor:[[WAUI flatBlue] colorWithAlphaComponent:0.4f] forState:UIControlStateHighlighted];
    b.titleLabel.font = [UIFont systemFontOfSize:14];
  } else {
  b = [WAUI glossyButton:title top:WA_RGB(252, 252, 253) bottom:WA_RGB(214, 218, 224) border:WA_RGB(150, 156, 166) frame:f];
  [b setTitleColor:WA_RGB(56, 84, 135) forState:UIControlStateNormal];
  [b setTitleShadowColor:[UIColor whiteColor] forState:UIControlStateNormal]; b.titleLabel.shadowOffset = CGSizeMake(0, 1);
  b.titleLabel.font = [UIFont boldSystemFontOfSize:14];
  }
  // icon + text are laid out by UIButton itself, as one group centred in the button (works at any width, 3 or 4 buttons)
  b.contentEdgeInsets = UIEdgeInsetsMake(0, 4, 0, 4);
  b.titleLabel.adjustsFontSizeToFitWidth = YES; b.titleLabel.minimumScaleFactor = 0.7; b.titleLabel.textAlignment = NSTextAlignmentCenter;
  if (icon >= 0) {
    [b setImage:[WAIcons actionGlyph:icon] forState:UIControlStateNormal];
    b.imageEdgeInsets = UIEdgeInsetsMake(0, -2, 0, 2); b.titleEdgeInsets = UIEdgeInsetsMake(0, 2, 0, -2);
  }
  [b addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];
  return b;
}

- (void)viewDidLoad {
  [super viewDidLoad];
  CGFloat W = self.view.bounds.size.width;
  // iPhone: the original screen (full-width photo, default light grouped background). iPad: framed square photo with name and number beside it, on the light iOS 6 grouped background.
  BOOL pad = (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad); CGFloat PH = 250;
  // background: nothing is set here, so the iPad uses exactly the same default grouped background as the iPhone (an explicit colour came out black on the iPad)
  UIView *h = [[UIView alloc] initWithFrame:CGRectMake(0, 0, W, pad ? 182 : PH + 66)];
  h.tag = 9000; h.backgroundColor = [UIColor clearColor];
  if (pad) {
  // square photo in a light frame with a soft shadow; name and number to its right
  UIImage *pic = _chat.groupPhoto ? _chat.groupPhoto : [WAUI avatarForName:_chat.name size:320];
  UIView *pf = [[UIView alloc] initWithFrame:CGRectMake(16, 16, 92, 92)];
  pf.tag = 9001; pf.backgroundColor = [UIColor colorWithWhite:0.97 alpha:1]; pf.layer.cornerRadius = 4;
  pf.layer.shadowColor = [UIColor blackColor].CGColor; pf.layer.shadowOpacity = 0.55; pf.layer.shadowOffset = CGSizeMake(0, 2); pf.layer.shadowRadius = 4;
  [h addSubview:pf];
  UIImageView *iv = [[UIImageView alloc] initWithImage:pic];
  iv.frame = CGRectMake(3, 3, 86, 86); iv.contentMode = UIViewContentModeScaleAspectFill; iv.clipsToBounds = YES; iv.layer.cornerRadius = 2; [pf addSubview:iv];
  UILabel *n = [[UILabel alloc] initWithFrame:CGRectMake(122, 30, W - 138, 26)];
  n.tag = 9003; n.font = [UIFont boldSystemFontOfSize:21]; n.text = _chat.name; n.adjustsFontSizeToFitWidth = YES; n.minimumScaleFactor = 0.7;
  n.backgroundColor = [UIColor clearColor]; n.textColor = [UIColor whiteColor]; n.shadowColor = [UIColor colorWithWhite:0 alpha:0.8]; n.shadowOffset = CGSizeMake(0, -1);
  if (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad) { n.textColor = [UIColor colorWithWhite:0.08 alpha:1]; n.shadowColor = [UIColor colorWithWhite:1 alpha:0.9]; n.shadowOffset = CGSizeMake(0, 1); }
  if ([WAUI flatTheme]) { n.textColor = [WAUI flatText]; n.shadowColor = nil; n.shadowOffset = CGSizeZero; }
  [h addSubview:n];
  UILabel *sub = [[UILabel alloc] initWithFrame:CGRectMake(122, 60, W - 138, 20)];
  sub.tag = 9004; sub.font = [UIFont systemFontOfSize:15]; sub.backgroundColor = [UIColor clearColor];
  sub.textColor = [UIColor colorWithRed:0.80 green:0.83 blue:0.87 alpha:1]; sub.shadowColor = [UIColor colorWithWhite:0 alpha:0.8]; sub.shadowOffset = CGSizeMake(0, -1);
  if (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad) { sub.textColor = [UIColor colorWithWhite:0.30 alpha:1]; sub.shadowColor = [UIColor colorWithWhite:1 alpha:0.9]; sub.shadowOffset = CGSizeMake(0, 1); }
  if ([WAUI flatTheme]) { sub.textColor = [WAUI flatSub]; sub.shadowColor = nil; sub.shadowOffset = CGSizeZero; }
  sub.text = _chat.isGroup ? [NSString stringWithFormat:WAT(@"%lu partecipanti"), (unsigned long)[_chat.members count]] : ([[self phone] length] ? [self phone] : @"");
  [h addSubview:sub];
  } else {
  UIImage *pic2 = _chat.groupPhoto ? _chat.groupPhoto : [WAUI avatarForName:_chat.name size:320];
  // full-width photo with a dark gradient and the name over it
  UIImageView *iv2 = [[UIImageView alloc] initWithImage:pic2];
  iv2.frame = CGRectMake(0, 0, W, PH); iv2.contentMode = UIViewContentModeScaleAspectFill; iv2.clipsToBounds = YES;
  iv2.tag = 9001; [h addSubview:iv2];
  UIView *shade = [[UIView alloc] initWithFrame:CGRectMake(0, PH - 90, W, 90)]; shade.tag = 9002;
  CAGradientLayer *gl = [CAGradientLayer layer]; gl.frame = CGRectMake(0, 0, 2000, 90);
  gl.colors = [NSArray arrayWithObjects:(id)[[UIColor colorWithWhite:0 alpha:0] CGColor], (id)[[UIColor colorWithWhite:0 alpha:0.75] CGColor], nil];
  [shade.layer addSublayer:gl]; [h addSubview:shade];
  UILabel *n2 = [[UILabel alloc] initWithFrame:CGRectMake(14, PH - 52, W - 28, 28)];
  n2.tag = 9003; n2.font = [UIFont boldSystemFontOfSize:22]; n2.text = _chat.name;
  n2.backgroundColor = [UIColor clearColor]; n2.textColor = [UIColor whiteColor]; n2.shadowColor = [UIColor blackColor]; n2.shadowOffset = CGSizeMake(0, 1);
  [h addSubview:n2];
  UILabel *sub2 = [[UILabel alloc] initWithFrame:CGRectMake(14, PH - 26, W - 28, 18)];
  sub2.tag = 9004; sub2.font = [UIFont systemFontOfSize:14]; sub2.backgroundColor = [UIColor clearColor];
  sub2.textColor = [UIColor colorWithWhite:0.9 alpha:1];
  sub2.text = _chat.isGroup ? [NSString stringWithFormat:WAT(@"%lu partecipanti"), (unsigned long)[_chat.members count]] : ([[self phone] length] ? [self phone] : @"");
  [h addSubview:sub2];
  }
  // quick actions
  BOOL canSave = [self canSaveContact];
  int nb = canSave ? 4 : 3;
  CGFloat bw = (W - 16 * 2 - 8 * (nb - 1)) / nb, by = pad ? 124 : PH + 12;
  if (_writeShortcut) [h addSubview:[self actionButton:WAT(@"Scrivi") icon:3 frame:CGRectMake(16, by, bw, 42) action:@selector(writeTapped)]];
  else [h addSubview:[self actionButton:WAT(@"Call") icon:0 frame:CGRectMake(16, by, bw, 42) action:@selector(callTapped)]];
  [h addSubview:[self actionButton:WAT(@"Video") icon:1 frame:CGRectMake(16 + bw + 8, by, bw, 42) action:@selector(videoTapped)]];
  [h addSubview:[self actionButton:_chat.muted ? WAT(@"Unmute") : WAT(@"Mute") icon:2 frame:CGRectMake(16 + 2 * (bw + 8), by, bw, 42) action:@selector(muteTapped:)]];
  if (canSave) [h addSubview:[self actionButton:WAT(@"Salva") icon:4 frame:CGRectMake(16 + 3 * (bw + 8), by, bw, 42) action:@selector(saveContactTapped)]];
  { int bt = 9011; for (UIView *v in [h subviews]) if ([v isKindOfClass:[UIButton class]]) v.tag = bt++; }
  self.tableView.tableHeaderView = h;
  if (self.inPanel) self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:WAT(@"Chiudi") style:UIBarButtonItemStyleBordered target:self action:@selector(closePanel)];
  if (!_chat.isGroup) self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:WAT(@"Modifica nome") style:UIBarButtonItemStyleBordered target:self action:@selector(editNameTapped)];
  if (!_chat.isGroup) {
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(aboutChanged) name:WAPresenceChanged object:nil];
    [[WAPairing live] fetchAboutOf:[self phoneDigits]];
  }
}
// The header is built before the table has its final width (the iPad detail pane is narrower), and autoresizing used to squash the three buttons to a negative width:
// every frame is therefore recomputed from the real width.
- (void)viewDidLayoutSubviews {
  [super viewDidLayoutSubviews];
  UIView *h = self.tableView.tableHeaderView; if (!h || h.tag != 9000) return;
  CGFloat W = self.tableView.bounds.size.width;
  if (W < 50) return;
  if (fabs(h.frame.size.width - W) > 0.5) h.frame = CGRectMake(0, 0, W, h.frame.size.height);
  BOOL pad = (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad); CGFloat PH = 250;
  if (pad) {
    [h viewWithTag:9003].frame = CGRectMake(122, 30, W - 138, 26);
    [h viewWithTag:9004].frame = CGRectMake(122, 60, W - 138, 20);
  } else {
    [h viewWithTag:9001].frame = CGRectMake(0, 0, W, PH);
    [h viewWithTag:9002].frame = CGRectMake(0, PH - 90, W, 90);
    [h viewWithTag:9003].frame = CGRectMake(14, PH - 52, W - 28, 28);
    [h viewWithTag:9004].frame = CGRectMake(14, PH - 26, W - 28, 18);
  }
  int nb = 0; while (nb < 4 && [h viewWithTag:9011 + nb]) nb++;
  if (nb < 1) return;
  CGFloat bw = (W - 16 * 2 - 8 * (nb - 1)) / nb, by = pad ? 124 : PH + 12;
  for (int i = 0; i < nb; i++) { UIView *b = [h viewWithTag:9011 + i]; b.frame = CGRectMake(16 + i * (bw + 8), by, bw, 42); b.autoresizingMask = UIViewAutoresizingNone; }
}

- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; }
- (void)closePanel { [(AppDelegate *)[UIApplication sharedApplication].delegate hideInfoPanel]; }

- (void)editNameTapped {
  UIAlertView *av = [[UIAlertView alloc] initWithTitle:WAT(@"Modifica nome") message:WAT(@"Il nome resta solo su questo telefono. Lascia vuoto per tornare al nome originale.") delegate:self cancelButtonTitle:WAT(@"Annulla") otherButtonTitles:WAT(@"Salva"), nil];
  av.alertViewStyle = UIAlertViewStylePlainTextInput; av.tag = 9411; [av textFieldAtIndex:0].text = _chat.name; [av textFieldAtIndex:0].autocapitalizationType = UITextAutocapitalizationTypeWords; [av show];
}
- (void)applyNewName:(NSString *)t {
  t = [t stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
  [WAChat setAlias:t forChatId:_chat.chatId];
  if (![t length]) { NSString *orig = nil; for (NSDictionary *d in [WAContacts cached]) if ([[d objectForKey:@"phone"] hasSuffix:_chat.phone ? _chat.phone : @"-"]) orig = [d objectForKey:@"name"]; _chat.name = orig ? orig : (_chat.phone ? [@"+" stringByAppendingString:_chat.phone] : _chat.name); }
  else _chat.name = t;
  UILabel *n = (UILabel *)[self.tableView.tableHeaderView viewWithTag:9003]; n.text = _chat.name;
  [[NSNotificationCenter defaultCenter] postNotificationName:WAStoreChanged object:nil];
  [[WAStore shared] saveNow];
}
// 4th quick action: only for a number that is not in the address book yet; it disappears once the contact is saved.
- (BOOL)canSaveContact {
  if (_chat.isGroup) return NO;
  NSString *d = [self phoneDigits];
  return [d length] >= 7 && ![WAContacts nameForPhone:d];
}
- (void)saveContactTapped {
  NSString *d = [self phoneDigits]; if (![d length]) return;
  NSString *push = [WAContacts pushNameForPhone:d];
  ABRecordRef person = ABPersonCreate();
  if ([push length]) ABRecordSetValue(person, kABPersonFirstNameProperty, (__bridge CFTypeRef)push, NULL);
  ABMutableMultiValueRef mv = ABMultiValueCreateMutable(kABMultiStringPropertyType);
  ABMultiValueAddValueAndLabel(mv, (__bridge CFTypeRef)[@"+" stringByAppendingString:d], kABPersonPhoneMobileLabel, NULL);
  ABRecordSetValue(person, kABPersonPhoneProperty, mv, NULL);
  CFRelease(mv);
  ABNewPersonViewController *np = [[ABNewPersonViewController alloc] init];
  np.displayedPerson = person; np.newPersonViewDelegate = self;
  CFRelease(person);
  UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:np];
  [self presentViewController:nav animated:YES completion:nil];
}
- (void)newPersonViewController:(ABNewPersonViewController *)vc didCompleteWithNewPerson:(ABRecordRef)person {
  NSString *name = nil;
  if (person) name = (__bridge_transfer NSString *)ABRecordCopyCompositeName(person);
  [self dismissViewControllerAnimated:YES completion:^{
    if (![name length]) return;                                  // cancelled
    [WAContacts load:^(NSArray *c) {
      [[WAStore shared] refreshNames];
      UIView *h = self.tableView.tableHeaderView;
      if (![self canSaveContact]) { [[h viewWithTag:9014] removeFromSuperview]; [h setNeedsLayout]; [self.view setNeedsLayout]; }
      UILabel *n = (UILabel *)[h viewWithTag:9003]; if ([_chat.name length]) n.text = _chat.name;
    }];
  }];
}
- (void)callTapped { WAOfferSystemCall(_chat, NO); }
- (void)videoTapped { WAOfferSystemCall(_chat, YES); }
- (void)muteTapped:(UIButton *)b {
  _chat.muted = !_chat.muted;
  [b setTitle:_chat.muted ? WAT(@"Unmute") : WAT(@"Mute") forState:UIControlStateNormal];
  [[NSNotificationCenter defaultCenter] postNotificationName:WAStoreChanged object:nil];
}

// Sections: 0 participants / info, 1 All Media + Archive, 2 Block
- (BOOL)realGroup { return _chat.isGroup && [_chat.groupJid length]; }
- (NSInteger)baseSections { return _chat.isGroup ? ([self realGroup] ? 3 : 2) : 3; }
- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return [self baseSections] + 1; }       // last section: bubble colours for this chat
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s {
  if (s == [self baseSections]) return 2;
  if (s == 0) return _chat.isGroup ? MAX(1, [_chat.members count]) + ([self realGroup] ? 1 : 0) : 3;
  if (s == 1) return [WASettings chatWallpaperForId:_chat.chatId] ? 4 : 3;   // All Media, Archive, wallpaper (+ reset)
  return 1;
}
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s { return (s == 0 && _chat.isGroup) ? WAT(@"Partecipanti") : nil; }
- (UIView *)tableView:(UITableView *)t viewForHeaderInSection:(NSInteger)s {
  NSString *ti = (s == 0 && _chat.isGroup) ? WAT(@"Partecipanti") : nil; if (![ti length] || UI_USER_INTERFACE_IDIOM() != UIUserInterfaceIdiomPad) return nil;     // iPhone: the default section title
  UIView *v = [[UIView alloc] initWithFrame:CGRectMake(0, 0, t.bounds.size.width, 34)];
  UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(20, 8, t.bounds.size.width - 40, 22)]; l.autoresizingMask = UIViewAutoresizingFlexibleWidth;
  l.backgroundColor = [UIColor clearColor]; l.font = [UIFont boldSystemFontOfSize:16]; l.textColor = [UIColor whiteColor];
  l.shadowColor = [UIColor colorWithWhite:0 alpha:0.8]; l.shadowOffset = CGSizeMake(0, -1); l.text = ti; [v addSubview:l];
  if (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad) { l.textColor = [UIColor colorWithRed:0.30 green:0.34 blue:0.42 alpha:1]; l.shadowColor = [UIColor colorWithWhite:1 alpha:0.9]; l.shadowOffset = CGSizeMake(0, 1); }
  if ([WAUI flatTheme]) { l.textColor = [WAUI flatSub]; l.shadowColor = nil; l.shadowOffset = CGSizeZero; }
  return v;
}
- (CGFloat)tableView:(UITableView *)t heightForHeaderInSection:(NSInteger)s { if (UI_USER_INTERFACE_IDIOM() != UIUserInterfaceIdiomPad) return UITableViewAutomaticDimension; return (s == 0 && _chat.isGroup) ? 34 : 14; }

- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
  UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
  c.textLabel.font = [UIFont boldSystemFontOfSize:16];
  NSInteger s = ip.section, r = ip.row;
  if (s == [self baseSections]) {
    BOOL o = r == 0; int ci = [WAUI chatBubbleIndex:_chat.chatId outgoing:o];
    c.textLabel.text = o ? WAT(@"Colore mie bolle") : WAT(@"Colore bolle ricevute");
    c.detailTextLabel.text = ci >= 0 ? [[WAUI bubbleColorNames] objectAtIndex:ci] : WAT(@"Predefinito");
    c.accessoryType = UITableViewCellAccessoryDisclosureIndicator; return c;
  }
  if (s == 0) {
    if (_chat.isGroup && [self realGroup] && r >= (NSInteger)[_chat.members count]) { c.textLabel.text = WAT(@"Aggiungi partecipante"); c.textLabel.textColor = WA_RGB(56, 84, 135); c.selectionStyle = UITableViewCellSelectionStyleBlue; return c; }
    if (_chat.isGroup) {
      c.textLabel.text = [_chat.members count] ? [_chat.members objectAtIndex:r] : WAT(@"Nessun partecipante");
      if ([_chat.members count]) {
        NSString *ph = (NSInteger)[_chat.memberPhones count] > r ? [_chat.memberPhones objectAtIndex:r] : @"";
        if (r == 0) ph = [WASettings string:@"wa_myphone" def:@""];
        UIImage *pic = [ph length] ? [WAStore personPhotoForPhone:ph] : nil;
        if (r == 0 && !pic) pic = [WASettings profilePhoto];
        if (!pic) pic = [WAUI avatarForName:[_chat.members objectAtIndex:r] size:80];
        c.imageView.image = [WAUI scaled:pic max:40];
        c.imageView.layer.cornerRadius = [WAUI flatTheme] ? 22 : 6; c.imageView.clipsToBounds = YES;
        if (r > 0 && [ph length]) { c.detailTextLabel.text = WAT(@"Scrivi"); c.detailTextLabel.textColor = WA_RGB(56, 84, 135); c.selectionStyle = UITableViewCellSelectionStyleBlue; return c; }
      }
    }
    else if (r == 0) {
      NSString *ab = [WAPairing aboutForPhone:[self phoneDigits]];
      c.textLabel.text = WAT(@"Info");
      c.detailTextLabel.text = ab ? ([ab length] ? ab : @"—") : WAT(@"Carico\u2026");
      c.detailTextLabel.lineBreakMode = NSLineBreakByTruncatingTail; c.detailTextLabel.font = [UIFont systemFontOfSize:14];
      if ([ab length]) c.selectionStyle = UITableViewCellSelectionStyleBlue; else c.selectionStyle = UITableViewCellSelectionStyleNone;
      return c;
    }
    else if (r == 1) { c.textLabel.text = WAT(@"Telefono"); c.detailTextLabel.text = [[self phone] length] ? [self phone] : @"—"; }
    else {
      c.textLabel.text = WAT(@"Avvisami quando è online"); c.textLabel.font = [UIFont boldSystemFontOfSize:15];
      UISwitch *sw = [[UISwitch alloc] init]; sw.on = [WAPairing notifyOnlineForPhone:[self phoneDigits]];
      [sw addTarget:self action:@selector(notifySwitch:) forControlEvents:UIControlEventValueChanged]; c.accessoryView = sw;
    }
    c.selectionStyle = UITableViewCellSelectionStyleNone;
  } else if (s == 1 && r == 0) {
    NSInteger n = 0;
    for (WAMessage *m in _chat.messages) if (m.kind == WAKindImage) n++;
    c.textLabel.text = WAT(@"All Media");
    c.detailTextLabel.text = [NSString stringWithFormat:@"%ld", (long)n];
    c.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
  } else if (s == 1 && r == 2) {
    c.textLabel.text = WAT(@"Sfondo chat");
    c.detailTextLabel.text = [WASettings chatWallpaperForId:_chat.chatId] ? WAT(@"Personalizzato") : WAT(@"Predefinito");
    c.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
  } else if (s == 1 && r == 3) {
    c.textLabel.text = WAT(@"Ripristina sfondo predefinito");
    c.textLabel.textColor = WA_RGB(200, 40, 30);
  } else if (s == 1) {
    c.textLabel.text = _chat.archived ? WAT(@"Unarchive") : WAT(@"Archive");
    c.textLabel.textColor = WA_RGB(56, 84, 135);
  } else if (s == 2 && _chat.isGroup) {
    c.textLabel.text = WAT(@"Esci dal gruppo"); c.textLabel.textColor = WA_RGB(200, 40, 30);
  } else {
    c.textLabel.text = WAT(@"Blocca contatto"); if (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad) c.textLabel.textColor = WA_RGB(200, 40, 30);
    UISwitch *sw = [[UISwitch alloc] init];
    sw.on = [WASettings isChatBlocked:_chat];
    [sw addTarget:self action:@selector(block:) forControlEvents:UIControlEventValueChanged];
    c.accessoryView = sw; c.selectionStyle = UITableViewCellSelectionStyleNone;
  }
  return c;
}

- (void)alertView:(UIAlertView *)av clickedButtonAtIndex:(NSInteger)i {
  if (av.tag == 9420) { if (i == av.cancelButtonIndex) [self.tableView reloadData]; else [WASettings setBlocked:YES name:_chat.name phone:_chat.phone]; return; }
  if (i == av.cancelButtonIndex) return;
  if (av.tag == 9411) { [self applyNewName:[av textFieldAtIndex:0].text]; return; }
  [[WAPairing live] groupLeave:_chat.groupJid];
  [self.navigationController popToRootViewControllerAnimated:YES];
}

- (void)block:(UISwitch *)sw {
  if (!sw.on) { [WASettings setBlocked:NO name:_chat.name phone:_chat.phone]; return; }
  UIAlertView *a = [[UIAlertView alloc] initWithTitle:WAT(@"Bloccare questo contatto?") message:WAT(@"Non riceverai più i suoi messaggi e le sue chiamate.") delegate:self cancelButtonTitle:WAT(@"Annulla") otherButtonTitles:WAT(@"Blocca"), nil]; a.tag = 9420; [a show];      // ask before blocking
}

- (CGFloat)tableView:(UITableView *)t heightForRowAtIndexPath:(NSIndexPath *)ip {
  return (ip.section == 0 && _chat.isGroup && ip.row < (NSInteger)[_chat.members count]) ? 54 : 44;
}

- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
  [t deselectRowAtIndexPath:ip animated:YES];
  if (ip.section == [self baseSections]) {
    UIActionSheet *as = [[UIActionSheet alloc] initWithTitle:ip.row == 0 ? WAT(@"Colore mie bolle") : WAT(@"Colore bolle ricevute") delegate:self cancelButtonTitle:nil destructiveButtonTitle:nil otherButtonTitles:nil];
    [as addButtonWithTitle:WAT(@"Predefinito")]; for (NSString *n in [WAUI bubbleColorNames]) [as addButtonWithTitle:n];
    as.cancelButtonIndex = [as addButtonWithTitle:WAT(@"Annulla")]; as.tag = 5500 + (int)ip.row;
    [as showInView:self.view]; return;
  }
  if (ip.section == 1 && ip.row == 2) { [self.navigationController pushViewController:[[WAWallpaperViewController alloc] initWithChatId:_chat.chatId] animated:YES]; return; }
  if (ip.section == 0 && !_chat.isGroup && ip.row == 0) {                      // read the whole Info text
    NSString *ab = [WAPairing aboutForPhone:[self phoneDigits]];
    if ([ab length]) { UIAlertView *av = [[UIAlertView alloc] initWithTitle:_chat.name message:ab delegate:nil cancelButtonTitle:@"OK" otherButtonTitles:nil]; [av show]; }
    return;
  }
  if (ip.section == 0 && _chat.isGroup && ip.row > 0 && ip.row < (NSInteger)[_chat.memberPhones count]) {       // private chat with a participant
    NSString *ph = [_chat.memberPhones objectAtIndex:ip.row];
    if ([ph length]) {
      WAChat *dest = [[WAStore shared] chatForPhone:ph create:YES];
      if (dest) { dest.archived = NO; [(AppDelegate *)[UIApplication sharedApplication].delegate pushChat:dest]; }
      return;
    }
  }
  if (ip.section == 0 && [self realGroup] && ip.row >= (NSInteger)[_chat.members count]) {
    ContactsViewController *cv = [[ContactsViewController alloc] init];
    NSString *gj = _chat.groupJid;
    cv.pickHandler = ^(NSDictionary *d) {
      NSString *ph = [WAPairing recipientUserForChatName:[d objectForKey:@"name"]];
      if (![ph length]) { [WAUI alert:WAT(@"Numero non valido.")]; return; }
      [[WAPairing live] groupAdd:[NSArray arrayWithObject:ph] to:gj];
      [WAUI alert:WAT(@"Richiesta inviata. L\u2019elenco si aggiorna a breve.")];
    };
    [self presentViewController:[[UINavigationController alloc] initWithRootViewController:cv] animated:YES completion:nil];
    return;
  }
  if (ip.section == 2 && _chat.isGroup) {
    UIAlertView *av = [[UIAlertView alloc] initWithTitle:WAT(@"Esci dal gruppo") message:WAT(@"Vuoi davvero uscire da questo gruppo?") delegate:self cancelButtonTitle:WAT(@"Annulla") otherButtonTitles:WAT(@"Esci"), nil];
    [av show];
    return;
  }
  if (ip.section == 1 && ip.row == 0) {
    [self.navigationController pushViewController:[[ChatMediaViewController alloc] initWithChat:_chat] animated:YES];
  } else if (ip.section == 1 && ip.row == 1) {
    _chat.archived = !_chat.archived;
    [[NSNotificationCenter defaultCenter] postNotificationName:WAStoreChanged object:nil];
    [t reloadData];
  } else if (ip.section == 1 && ip.row == 2) {
    if (![UIImagePickerController isSourceTypeAvailable:UIImagePickerControllerSourceTypePhotoLibrary]) { [WAUI alert:WAT(@"Libreria foto non disponibile.")]; return; }
    UIImagePickerController *p = [[UIImagePickerController alloc] init];
    p.sourceType = UIImagePickerControllerSourceTypePhotoLibrary; p.delegate = self;
    if (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad) {
      _pop = [[UIPopoverController alloc] initWithContentViewController:p];
      [_pop presentPopoverFromRect:[t rectForRowAtIndexPath:ip] inView:t permittedArrowDirections:UIPopoverArrowDirectionAny animated:YES];
    } else [self presentViewController:p animated:YES completion:nil];
  } else if (ip.section == 1 && ip.row == 3) {
    [WASettings setChatWallpaper:nil forId:_chat.chatId];
    [t reloadData];
  }
}

- (void)imagePickerController:(UIImagePickerController *)p didFinishPickingMediaWithInfo:(NSDictionary *)info {
  UIImage *img = [info objectForKey:UIImagePickerControllerOriginalImage];
  if (img) [WASettings setChatWallpaper:[WAUI scaled:img max:960] forId:_chat.chatId];
  if (_pop) { [_pop dismissPopoverAnimated:YES]; _pop = nil; } else [self dismissViewControllerAnimated:YES completion:nil];
  [self.tableView reloadData];
}
- (void)imagePickerControllerDidCancel:(UIImagePickerController *)p {
  if (_pop) { [_pop dismissPopoverAnimated:YES]; _pop = nil; } else [self dismissViewControllerAnimated:YES completion:nil];
}
- (void)actionSheet:(UIActionSheet *)s clickedButtonAtIndex:(NSInteger)i {
  if (s.tag != 5500 && s.tag != 5501) return;
  if (i == s.cancelButtonIndex) return;
  [WAUI setChatBubbleIndex:(int)i - 1 outgoing:s.tag == 5500 forChat:_chat.chatId];
  [self.tableView reloadData];
}
@end

#pragma mark - Wallpapers

@interface WAWallpaperViewController () <UIImagePickerControllerDelegate, UINavigationControllerDelegate>
@end

// Bundled doodle wallpapers: 7 portrait ones for the iPhone (wp_p1..7.jpg) and 7 landscape ones for the iPad (wp_l1..7.jpg). Thumbnails are made once, on demand.
#define WA_DOODLES 7
static NSString *DoodlePath(int i) {
  return [[NSBundle mainBundle] pathForResource:[NSString stringWithFormat:@"wp_%c%d", UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad ? 'l' : 'p', i + 1] ofType:@"jpg"];
}
static UIImage *DoodleThumb(int i) {
  static UIImage *cache[WA_DOODLES];
  if (i < 0 || i >= WA_DOODLES) return nil;
  if (!cache[i]) {
    NSString *path = DoodlePath(i); UIImage *src = path ? [UIImage imageWithContentsOfFile:path] : nil; if (!src) return nil;
    CGSize box = CGSizeMake(54, 72), sz = src.size; CGFloat k = MAX(box.width / sz.width, box.height / sz.height);
    UIGraphicsBeginImageContextWithOptions(box, YES, 0);
    [src drawInRect:CGRectMake((box.width - sz.width * k) / 2, (box.height - sz.height * k) / 2, sz.width * k, sz.height * k)];
    cache[i] = UIGraphicsGetImageFromCurrentImageContext(); UIGraphicsEndImageContext();
  }
  return cache[i];
}
@implementation WAWallpaperViewController {
  NSString *_cid; UIPopoverController *_pop;
}
- (id)initWithChatId:(NSString *)chatId { self = [super initWithStyle:UITableViewStyleGrouped]; if (self) { _cid = chatId; self.title = WAT(@"Sfondo chat"); } return self; }
- (NSString *)key { return [_cid length] ? _cid : @"globaldefault"; }
- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return 2; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return s == 0 ? 2 : WA_DOODLES; }
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s { return s == 1 ? WAT(@"Sfondi predefiniti") : nil; }
- (CGFloat)tableView:(UITableView *)t heightForRowAtIndexPath:(NSIndexPath *)ip { return ip.section >= 1 ? 76 : 44; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
  UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
  c.textLabel.font = [UIFont boldSystemFontOfSize:16];
  if (ip.section == 0) {
    c.textLabel.text = ip.row == 0 ? WAT(@"Scegli dalla libreria foto\u2026") : WAT(@"Predefinito");
    c.textLabel.textColor = ip.row == 0 ? WA_RGB(56, 84, 135) : WA_RGB(200, 40, 30);
  } else {
    c.textLabel.text = [NSString stringWithFormat:@"Doodle %d", (int)ip.row + 1];
    c.imageView.image = DoodleThumb((int)ip.row); c.imageView.layer.borderWidth = 1; c.imageView.layer.borderColor = [[UIColor colorWithWhite:0.5 alpha:0.6] CGColor];
  }
  return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
  [t deselectRowAtIndexPath:ip animated:YES];
  if (ip.section == 1) {
    NSString *dp = DoodlePath((int)ip.row); UIImage *di = dp ? [UIImage imageWithContentsOfFile:dp] : nil;
    if (di) [WASettings setChatWallpaper:[WAUI scaled:di max:960] forId:[self key]];
    [[NSNotificationCenter defaultCenter] postNotificationName:WAStoreChanged object:nil];
    [self.navigationController popViewControllerAnimated:YES];
  } else if (ip.row == 1) {
    [WASettings setChatWallpaper:nil forId:[self key]];
    [self.navigationController popViewControllerAnimated:YES];
  } else {
    if (![UIImagePickerController isSourceTypeAvailable:UIImagePickerControllerSourceTypePhotoLibrary]) { [WAUI alert:WAT(@"Libreria foto non disponibile.")]; return; }
    UIImagePickerController *p = [[UIImagePickerController alloc] init];
    p.sourceType = UIImagePickerControllerSourceTypePhotoLibrary; p.delegate = self;
    if (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad) {
      _pop = [[UIPopoverController alloc] initWithContentViewController:p];
      [_pop presentPopoverFromRect:[t rectForRowAtIndexPath:ip] inView:t permittedArrowDirections:UIPopoverArrowDirectionAny animated:YES];
    } else [self presentViewController:p animated:YES completion:nil];
  }
}
- (void)imagePickerController:(UIImagePickerController *)p didFinishPickingMediaWithInfo:(NSDictionary *)info {
  UIImage *img = [info objectForKey:UIImagePickerControllerOriginalImage];
  if (img) [WASettings setChatWallpaper:[WAUI scaled:img max:960] forId:[self key]];
  if (_pop) { [_pop dismissPopoverAnimated:YES]; _pop = nil; } else [self dismissViewControllerAnimated:YES completion:nil];
  [self.navigationController popViewControllerAnimated:YES];
}
- (void)imagePickerControllerDidCancel:(UIImagePickerController *)p {
  if (_pop) { [_pop dismissPopoverAnimated:YES]; _pop = nil; } else [self dismissViewControllerAnimated:YES completion:nil];
}
@end

#pragma mark - Chat media

@implementation ChatMediaViewController {
  WAChat *_chat;
  NSMutableArray *_imgs;
}

- (id)initWithChat:(WAChat *)chat {
  UICollectionViewFlowLayout *l = [[UICollectionViewFlowLayout alloc] init];
  l.itemSize = CGSizeMake(76, 76); l.minimumInteritemSpacing = 2; l.minimumLineSpacing = 2;
  l.sectionInset = UIEdgeInsetsMake(2, 2, 2, 2);
  self = [super initWithCollectionViewLayout:l];
  if (self) { _chat = chat; self.title = WAT(@"Media condivisi"); }
  return self;
}

- (void)viewDidLoad {
  [super viewDidLoad];
  self.collectionView.backgroundColor = [WAUI linen];
  [self.collectionView registerClass:[UICollectionViewCell class] forCellWithReuseIdentifier:@"i"];
  _imgs = [NSMutableArray array];                                // WAMessage items, loaded lazily cell by cell (no big up-front decode)
  for (WAMessage *m in _chat.messages) {
    if (m.kind == WAKindImage) [_imgs addObject:m];
    else if (m.kind == WAKindAlbum) for (WAMessage *it in m.albumItems) if (it.kind == WAKindImage) [_imgs addObject:it];
  }
}
- (void)viewWillLayoutSubviews {
  [super viewWillLayoutSubviews];
  CGFloat w = self.collectionView.bounds.size.width, gap = 2; int cols = MAX(3, (int)floorf((w - gap) / (78 + gap)));
  CGFloat side = floorf((w - gap * (cols + 1)) / cols);
  UICollectionViewFlowLayout *l = (UICollectionViewFlowLayout *)self.collectionView.collectionViewLayout;
  if (l.itemSize.width != side) { l.itemSize = CGSizeMake(side, side); [l invalidateLayout]; }       // square cells that exactly fill each row
}
- (NSInteger)collectionView:(UICollectionView *)cv numberOfItemsInSection:(NSInteger)s { return [_imgs count]; }
- (UICollectionViewCell *)collectionView:(UICollectionView *)cv cellForItemAtIndexPath:(NSIndexPath *)ip {
  UICollectionViewCell *c = [cv dequeueReusableCellWithReuseIdentifier:@"i" forIndexPath:ip];
  c.backgroundColor = [UIColor colorWithWhite:0.80 alpha:1];     // a cell is always visible, even while its picture is missing
  UIImageView *iv = (UIImageView *)[c.contentView viewWithTag:7];
  if (!iv) {
    iv = [[UIImageView alloc] initWithFrame:c.contentView.bounds];
    iv.tag = 7; iv.contentMode = UIViewContentModeScaleAspectFill; iv.clipsToBounds = YES; iv.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [c.contentView addSubview:iv];
  }
  iv.frame = c.contentView.bounds;
  WAMessage *m = [_imgs objectAtIndex:ip.item]; [m ensureImage];
  iv.image = m.image;
  return c;
}
- (void)collectionView:(UICollectionView *)cv didSelectItemAtIndexPath:(NSIndexPath *)ip {
  WAMessage *m = [_imgs objectAtIndex:ip.item]; [m ensureImage]; if (!m.image) return;
  PhotoViewerViewController *v = [[PhotoViewerViewController alloc] initWithImage:m.image];
  [self presentViewController:[[UINavigationController alloc] initWithRootViewController:v] animated:YES completion:nil];
}
@end

#pragma mark - Status / stories

@interface StatusStoriesViewController () <UIActionSheetDelegate, UIImagePickerControllerDelegate, UINavigationControllerDelegate>
@end


// Status pictures are always 3:4 (720x960): the photo is fitted in the middle on black, so it looks the same on every phone.
static UIImage *StatusFrame34(UIImage *im) {
  CGSize T = CGSizeMake(720, 960);
  UIGraphicsBeginImageContextWithOptions(T, YES, 1);
  [[UIColor blackColor] setFill]; UIRectFill(CGRectMake(0, 0, T.width, T.height));
  CGFloat sc = MIN(T.width / im.size.width, T.height / im.size.height);
  CGSize d = CGSizeMake(floorf(im.size.width * sc), floorf(im.size.height * sc));
  [im drawInRect:CGRectMake(floorf((T.width - d.width) / 2), floorf((T.height - d.height) / 2), d.width, d.height)];
  UIImage *r = UIGraphicsGetImageFromCurrentImageContext(); UIGraphicsEndImageContext();
  return r ? r : im;
}

@implementation StatusStoriesViewController {
  NSArray *_mine, *_others;
  UIPopoverController *_pop;
  BOOL _stDirty;
}

- (id)init {
  self = [super initWithStyle:UITableViewStyleGrouped];
  if (self) self.title = WAT(@"Status (24 ore)");
  return self;
}

- (void)viewDidLoad {
  [super viewDidLoad];
  [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(storeChangedForStatuses) name:WAStoreChanged object:nil];
  [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(statusAddNote:) name:@"WAStatusAdd" object:nil];   // new statuses show up while the screen is open
  if ([UIRefreshControl class]) {                               // pull down: reconnect, fetch what the server kept for us, refresh the list
    UIRefreshControl *rc = [[UIRefreshControl alloc] init];
    [rc addTarget:self action:@selector(pullRefresh:) forControlEvents:UIControlEventValueChanged];
    self.refreshControl = rc;
  }
}
- (void)pullRefresh:(UIRefreshControl *)rc {
  WAPairing *p = [WAPairing live];
  if (p) [p resyncNow];
  [self pullPoll:[NSNumber numberWithInt:0]];
}
- (void)pullPoll:(NSNumber *)n {
  WAPairing *p = [WAPairing live];
  if (!p || [p resyncDone] || [n intValue] >= 24) {
    [self rebuildStatuses];
    [self.refreshControl endRefreshing];
    return;
  }
  [self performSelector:@selector(pullPoll:) withObject:[NSNumber numberWithInt:[n intValue] + 1] afterDelay:0.5];
}
- (void)dealloc { [NSObject cancelPreviousPerformRequestsWithTarget:self]; [[NSNotificationCenter defaultCenter] removeObserver:self]; }
- (void)viewWillAppear:(BOOL)animated {
  [super viewWillAppear:animated];
  [self rebuildStatuses];
}
// WAStoreChanged can be posted from any thread, many times a second: hop to the main thread, coalesce, and only redraw while the list is on screen.
- (void)storeChangedForStatuses {
  if (![NSThread isMainThread]) { dispatch_async(dispatch_get_main_queue(), ^{ [self storeChangedForStatuses]; }); return; }
  if (!self.isViewLoaded || !self.view.window) { _stDirty = YES; return; }
  [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(rebuildStatuses) object:nil];
  [self performSelector:@selector(rebuildStatuses) withObject:nil afterDelay:0.3];
}
- (void)rebuildStatuses {
  _stDirty = NO;
  [[WAStatusStore shared] purgeExpired];
  NSMutableArray *a = [NSMutableArray array], *b = [NSMutableArray array];
  NSMutableDictionary *by = [NSMutableDictionary dictionary];
  for (WAStatus *s in [WAStatusStore shared].items) {          // items are newest first
    if (s.mine) { [a insertObject:s atIndex:0]; continue; }     // mine: oldest first for playback
    if ([s.name hasPrefix:@"+"]) {                              // saved under a raw LID number: show the real name now that we may know it
      NSString *d = [s.name substringFromIndex:1], *real = [[WASignal shared] userForLid:d]; if ([real length]) d = real;
      NSString *cn = [WAContacts nameForPhone:d];
      if (![cn length]) { NSString *pn = [WAContacts pushNameForPhone:d]; if ([pn length]) cn = [pn hasPrefix:@"~"] ? pn : [@"~" stringByAppendingString:pn]; }
      if ([cn length]) s.name = cn; else if ([real length]) s.name = [@"+" stringByAppendingString:real];
      if (![s.phone length] && [real length]) s.phone = real;
    }
    NSString *k = s.name ? s.name : @"?";
    NSMutableArray *g = [by objectForKey:k];
    if (!g) { g = [NSMutableArray array]; [by setObject:g forKey:k]; [b addObject:g]; }   // groups ordered by newest status
    [g insertObject:s atIndex:0];
  }
  _mine = a; _others = b;
  [self.tableView reloadData];
}

static NSString *Ago(NSDate *d) {
  int m = (int)([[NSDate date] timeIntervalSinceDate:d] / 60);
  if (m < 1) return WAT(@"Adesso");
  if (m < 60) return [NSString stringWithFormat:WAT(@"%d min fa"), m];
  return [NSString stringWithFormat:WAT(@"%d h fa"), m / 60];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return 2; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return s == 0 ? [_mine count] + 1 : [_others count]; }
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s { return s == 0 ? WAT(@"Il mio status") : WAT(@"Aggiornamenti recenti"); }
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s {
  return (s == 1 && ![_others count]) ? WAT(@"Gli status dei tuoi contatti compariranno qui quando li pubblicano (24 ore).") : nil;
}

- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
  UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
  if (ip.section == 0 && ip.row == [_mine count]) {
    c.textLabel.text = WAT(@"Aggiungi al mio status");
    c.detailTextLabel.text = WAT(@"Scatta o scegli una foto (visibile 24 ore)");
    c.imageView.image = [WAUI avatarForName:@"+" size:44];
    c.textLabel.textColor = WA_RGB(56, 84, 135);
    return c;
  }
  NSArray *grp = ip.section == 1 ? [_others objectAtIndex:ip.row] : nil;
  WAStatus *s = ip.section == 0 ? [_mine objectAtIndex:ip.row] : [grp lastObject];   // newest of the person
  c.imageView.image = WAStatusThumb(s.image);                 // same square size for every status, whatever the shape of the photo
  c.imageView.layer.cornerRadius = [WAUI flatTheme] ? 22 : 6; c.imageView.clipsToBounds = YES;
  c.textLabel.text = s.mine ? WAT(@"Il tuo status") : s.name;
  c.textLabel.font = [UIFont boldSystemFontOfSize:16];
  BOOL allSeen = YES; for (WAStatus *x in grp) if (!x.viewed) allSeen = NO;
  c.textLabel.textColor = (!s.mine && allSeen) ? [UIColor grayColor] : [UIColor blackColor];
  NSTimeInterval left = 86400 - [[NSDate date] timeIntervalSinceDate:s.date];
  c.detailTextLabel.text = s.mine ? [NSString stringWithFormat:WAT(@"%@ \u2022 scade tra %d h"), Ago(s.date), (int)(left / 3600)]
    : ([grp count] > 1 ? [NSString stringWithFormat:WAT(@"%lu status \u2022 %@"), (unsigned long)[grp count], Ago(s.date)] : Ago(s.date));
  c.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
  return c;
}

- (BOOL)tableView:(UITableView *)t canEditRowAtIndexPath:(NSIndexPath *)ip { return ip.section == 0 && ip.row < (NSInteger)[_mine count]; }
- (NSString *)tableView:(UITableView *)t titleForDeleteConfirmationButtonForRowAtIndexPath:(NSIndexPath *)ip { return WAT(@"Elimina"); }
- (void)tableView:(UITableView *)t commitEditingStyle:(UITableViewCellEditingStyle)es forRowAtIndexPath:(NSIndexPath *)ip {
  if (es != UITableViewCellEditingStyleDelete || ip.section != 0 || ip.row >= (NSInteger)[_mine count]) return;
  [[WAStatusStore shared] deleteStatus:[_mine objectAtIndex:ip.row]];
  [self viewWillAppear:NO];
}

- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
  [t deselectRowAtIndexPath:ip animated:YES];
  if (ip.section == 0 && ip.row == [_mine count]) {
    UIActionSheet *s = [[UIActionSheet alloc] initWithTitle:nil delegate:self cancelButtonTitle:WAT(@"Annulla") destructiveButtonTitle:nil
      otherButtonTitles:WAT(@"Scatta foto"), WAT(@"Scegli dalla libreria"), nil];
    [s showInView:self.view];
    return;
  }
  NSArray *group = ip.section == 0 ? _mine : [_others objectAtIndex:ip.row];
  NSUInteger st = ip.section == 0 ? (NSUInteger)ip.row : 0;
  if (ip.section == 1) { for (NSUInteger q = 0; q < [group count]; q++) if (![[group objectAtIndex:q] viewed]) { st = q; break; } }
  StatusPlayerViewController *pv = [[StatusPlayerViewController alloc] initWithStatuses:group startIndex:st];
  [self presentViewController:pv animated:YES completion:nil];
}

- (void)actionSheet:(UIActionSheet *)s clickedButtonAtIndex:(NSInteger)i {
  if (i == s.cancelButtonIndex) return;
  UIImagePickerControllerSourceType st = (i == 0) ? UIImagePickerControllerSourceTypeCamera : UIImagePickerControllerSourceTypePhotoLibrary;
  if (![UIImagePickerController isSourceTypeAvailable:st]) { [WAUI alert:WAT(@"Non disponibile su questo dispositivo.")]; return; }
  UIImagePickerController *p = [[UIImagePickerController alloc] init];
  p.sourceType = st; p.delegate = self;
  if (st == UIImagePickerControllerSourceTypePhotoLibrary && UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad) {
    _pop = [[UIPopoverController alloc] initWithContentViewController:p];
    [_pop presentPopoverFromRect:CGRectMake(self.view.bounds.size.width / 2, 100, 1, 1) inView:self.view permittedArrowDirections:UIPopoverArrowDirectionAny animated:YES];
  } else [self presentViewController:p animated:YES completion:nil];
}

- (void)imagePickerController:(UIImagePickerController *)p didFinishPickingMediaWithInfo:(NSDictionary *)info {
  UIImage *img = [info objectForKey:UIImagePickerControllerOriginalImage];
  p.delegate = nil;
  if (img) img = [WAUI scaled:img max:1280];
  void (^edit)(void) = ^{ if (img) [self editAndPost:img]; };
  if (_pop) { [_pop dismissPopoverAnimated:YES]; _pop = nil; dispatch_async(dispatch_get_main_queue(), edit); }
  else [self dismissViewControllerAnimated:YES completion:edit];
}
- (void)editAndPost:(UIImage *)img {                                    // photo editor, then publish as a 24 h status
  StatusEditorViewController *ed = [[StatusEditorViewController alloc] initWithImage:img];
  ed.completion = ^(UIImage *fin) {
    if (fin) {
      fin = StatusFrame34(fin);
      NSString *stId = [WAPairing newMessageId];
      [[WAStatusStore shared] addMine:fin sid:stId];
      NSMutableArray *ph = [NSMutableArray array];
      for (WAChat *c in [WAStore shared].chats) if (!c.isGroup && [c.phone length] && [ph count] < 40) [ph addObject:c.phone];   // most recent 100 chats: encrypting for every contact takes too long on iOS 6
      NSData *jpg = UIImageJPEGRepresentation(fin, 0.8);
      BOOL sent = [[WAPairing live] publishStatusImage:jpg width:(int)fin.size.width height:(int)fin.size.height caption:nil msgId:stId recipients:ph];
      [WAUI alert:sent ? WAT(@"Stato pubblicato: lo vedranno i tuoi contatti per 24 ore.") : WAT(@"Non sei connesso: lo stato \u00e8 salvato solo su questo telefono.")];
    }
    [self viewWillAppear:NO]; [self.tableView reloadData];
  };
  [self presentViewController:[[UINavigationController alloc] initWithRootViewController:ed] animated:YES completion:nil];
}

// Round buttons of the iPad pane on the right (Status): "text" = a plain coloured card to write on, "photo" = camera / library sheet.
- (void)statusAddNote:(NSNotification *)n {
  if (!self.view.window) return;
  if ([n.object isEqual:@"text"]) {
    CGSize sz = CGSizeMake(720, 960);
    UIGraphicsBeginImageContextWithOptions(sz, YES, 1);
    CGContextRef c = UIGraphicsGetCurrentContext();
    CGColorSpaceRef sp = CGColorSpaceCreateDeviceRGB();
    CGFloat cols[8] = {0.20, 0.62, 0.35, 1,  0.04, 0.30, 0.20, 1};
    CGGradientRef g = CGGradientCreateWithColorComponents(sp, cols, NULL, 2);
    CGContextDrawLinearGradient(c, g, CGPointMake(0, 0), CGPointMake(0, sz.height), 0);
    CGGradientRelease(g); CGColorSpaceRelease(sp);
    UIImage *bg = UIGraphicsGetImageFromCurrentImageContext(); UIGraphicsEndImageContext();
    [self editAndPost:bg];
    return;
  }
  UIActionSheet *s = [[UIActionSheet alloc] initWithTitle:nil delegate:self cancelButtonTitle:WAT(@"Annulla") destructiveButtonTitle:nil
    otherButtonTitles:WAT(@"Scatta foto"), WAT(@"Scegli dalla libreria"), nil];
  [s showInView:self.view];
}
- (void)imagePickerControllerDidCancel:(UIImagePickerController *)p {
  if (_pop) { [_pop dismissPopoverAnimated:YES]; _pop = nil; } else [self dismissViewControllerAnimated:YES completion:nil];
}
@end


#pragma mark - Status editor (draw + text over the photo)

@interface WAEditCanvas : UIView
@property (nonatomic, strong) UIImage *image;
@property (nonatomic, strong) UIColor *color;
@property (nonatomic, assign) BOOL drawing;
- (void)undo;
- (BOOL)hasStrokes;
- (UIImage *)render;
@end

@implementation WAEditCanvas {
  NSMutableArray *_strokes;       // each: @{ @"color": UIColor, @"pts": NSMutableArray of NSValue(CGPoint) } in image-fit coordinates (0..1 of fit rect)
  NSMutableDictionary *_cur;
}
- (id)initWithFrame:(CGRect)f {
  self = [super initWithFrame:f];
  if (self) { _strokes = [NSMutableArray array]; self.backgroundColor = [UIColor blackColor]; self.multipleTouchEnabled = NO; _color = [UIColor redColor]; self.contentMode = UIViewContentModeRedraw; }
  return self;
}
- (CGRect)fitRect {
  if (!_image) return self.bounds;
  CGSize is = _image.size, bs = self.bounds.size;
  if (is.width < 1 || is.height < 1) return self.bounds;
  CGFloat k = MIN(bs.width / is.width, bs.height / is.height);
  CGSize d = CGSizeMake(is.width * k, is.height * k);
  return CGRectMake((bs.width - d.width) / 2, (bs.height - d.height) / 2, d.width, d.height);
}
- (BOOL)hasStrokes { return [_strokes count] > 0; }
- (void)undo { if ([_strokes count]) { [_strokes removeLastObject]; [self setNeedsDisplay]; } }

- (void)paintStrokesInRect:(CGRect)r scale:(CGFloat)k {
  CGContextRef c = UIGraphicsGetCurrentContext();
  CGContextSetLineCap(c, kCGLineCapRound); CGContextSetLineJoin(c, kCGLineJoinRound);
  for (NSDictionary *st in _strokes) {
    NSArray *pts = [st objectForKey:@"pts"];
    [(UIColor *)[st objectForKey:@"color"] setStroke];
    CGContextSetLineWidth(c, 6 * k);
    for (NSUInteger i = 0; i < [pts count]; i++) {
      CGPoint p = [[pts objectAtIndex:i] CGPointValue];
      CGPoint q = CGPointMake(r.origin.x + p.x * r.size.width, r.origin.y + p.y * r.size.height);
      if (i == 0) { CGContextMoveToPoint(c, q.x, q.y); CGContextAddLineToPoint(c, q.x + 0.1, q.y); }
      else CGContextAddLineToPoint(c, q.x, q.y);
    }
    CGContextStrokePath(c);
  }
}
- (void)drawRect:(CGRect)rect {
  CGRect fr = [self fitRect];
  [_image drawInRect:fr];
  [self paintStrokesInRect:fr scale:1];
}
- (CGPoint)norm:(UITouch *)t {
  CGRect fr = [self fitRect];
  CGPoint p = [t locationInView:self];
  CGFloat x = (p.x - fr.origin.x) / MAX(1, fr.size.width), y = (p.y - fr.origin.y) / MAX(1, fr.size.height);
  return CGPointMake(MIN(1, MAX(0, x)), MIN(1, MAX(0, y)));
}
- (void)touchesBegan:(NSSet *)ts withEvent:(UIEvent *)e {
  if (!_drawing) { [super touchesBegan:ts withEvent:e]; return; }
  _cur = [NSMutableDictionary dictionaryWithObjectsAndKeys:_color, @"color", [NSMutableArray arrayWithObject:[NSValue valueWithCGPoint:[self norm:[ts anyObject]]]], @"pts", nil];
  [_strokes addObject:_cur];
  [self setNeedsDisplay];
}
- (void)touchesMoved:(NSSet *)ts withEvent:(UIEvent *)e {
  if (!_drawing || !_cur) { [super touchesMoved:ts withEvent:e]; return; }
  [[_cur objectForKey:@"pts"] addObject:[NSValue valueWithCGPoint:[self norm:[ts anyObject]]]];
  [self setNeedsDisplay];
}
- (void)touchesEnded:(NSSet *)ts withEvent:(UIEvent *)e { _cur = nil; [super touchesEnded:ts withEvent:e]; }
- (void)touchesCancelled:(NSSet *)ts withEvent:(UIEvent *)e { _cur = nil; [super touchesCancelled:ts withEvent:e]; }

// Composite = photo + strokes + every text label (subviews tagged 500), at the photo's own resolution.
- (UIImage *)render {
  CGRect fr = [self fitRect];
  CGSize out = _image.size;
  if (out.width < 1) return nil;
  CGFloat k = out.width / MAX(1, fr.size.width);
  UIGraphicsBeginImageContextWithOptions(out, YES, 1);
  [_image drawInRect:CGRectMake(0, 0, out.width, out.height)];
  [self paintStrokesInRect:CGRectMake(0, 0, out.width, out.height) scale:k];
  CGContextRef c = UIGraphicsGetCurrentContext();
  for (UIView *v in self.subviews) {
    if (v.tag != 500 || ![v isKindOfClass:[UILabel class]]) continue;
    UILabel *l = (UILabel *)v;
    CGPoint ctr = CGPointMake((l.center.x - fr.origin.x) * k, (l.center.y - fr.origin.y) * k);
    CGContextSaveGState(c);
    CGContextTranslateCTM(c, ctr.x, ctr.y);
    CGContextScaleCTM(c, k, k);
    CGContextTranslateCTM(c, -l.bounds.size.width / 2, -l.bounds.size.height / 2);
    [l.layer renderInContext:c];
    CGContextRestoreGState(c);
  }
  UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
  UIGraphicsEndImageContext();
  return img;
}
@end

@interface StatusEditorViewController () <UIAlertViewDelegate>
@end

@implementation StatusEditorViewController {
  UIImage *_image;
  WAEditCanvas *_canvas;
  UIView *_tools;
  UIButton *_penBtn;
  NSArray *_colors;
  NSUInteger _ci;
  UIView *_dragging;
}

- (id)initWithImage:(UIImage *)image {
  self = [super init];
  if (self) { _image = image; self.title = WAT(@"Nuovo status"); }
  return self;
}

- (void)viewDidLoad {
  [super viewDidLoad];
  self.view.backgroundColor = [UIColor blackColor];
  _colors = [NSArray arrayWithObjects:[UIColor redColor], [UIColor whiteColor], [UIColor yellowColor], [UIColor greenColor],
    [UIColor cyanColor], [UIColor magentaColor], [UIColor blackColor], nil];
  _canvas = [[WAEditCanvas alloc] initWithFrame:CGRectZero];
  _canvas.image = _image;
  [self.view addSubview:_canvas];
  _tools = [[UIView alloc] initWithFrame:CGRectZero];
  _tools.backgroundColor = [UIColor colorWithWhite:0 alpha:0.75];
  [self.view addSubview:_tools];

  NSArray *titles = [NSArray arrayWithObjects:WAT(@"Penna"), WAT(@"Testo"), WAT(@"Colore"), WAT(@"Annulla"), nil];
  SEL sels[4] = { @selector(togglePen), @selector(addText), @selector(nextColor), @selector(undo) };
  for (int i = 0; i < 4; i++) {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
    b.tag = 10 + i;
    b.titleLabel.font = [UIFont boldSystemFontOfSize:14];
    b.titleLabel.adjustsFontSizeToFitWidth = YES;
    [b setTitle:[titles objectAtIndex:i] forState:UIControlStateNormal];
    [b setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    b.layer.cornerRadius = 6; b.layer.borderWidth = 1; b.layer.borderColor = [[UIColor colorWithWhite:1 alpha:0.6] CGColor];
    [b addTarget:self action:sels[i] forControlEvents:UIControlEventTouchUpInside];
    [_tools addSubview:b];
    if (i == 0) _penBtn = b;
  }
  self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:WAT(@"Annulla") style:UIBarButtonItemStyleBordered target:self action:@selector(cancel)];
  self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:WAT(@"Pubblica") style:UIBarButtonItemStyleDone target:self action:@selector(post)];
  [self refreshColor];
}

- (BOOL)shouldAutorotate { return NO; }
- (NSUInteger)supportedInterfaceOrientations { return UIInterfaceOrientationMaskPortrait; }

- (void)viewDidLayoutSubviews {
  [super viewDidLayoutSubviews];
  CGFloat w = self.view.bounds.size.width, h = self.view.bounds.size.height, th = 52;
  _canvas.frame = CGRectMake(0, 0, w, h - th);
  _tools.frame = CGRectMake(0, h - th, w, th);
  CGFloat bw = (w - 10 * 5) / 4;
  for (int i = 0; i < 4; i++) [_tools viewWithTag:10 + i].frame = CGRectMake(10 + i * (bw + 10), 10, bw, 32);
  [_canvas setNeedsDisplay];
}

- (void)refreshColor {
  UIColor *c = [_colors objectAtIndex:_ci];
  _canvas.color = c;
  UIButton *cb = (UIButton *)[_tools viewWithTag:12];
  cb.backgroundColor = c;
  [cb setTitleColor:(_ci == 1 || _ci == 2 || _ci == 3 || _ci == 4) ? [UIColor blackColor] : [UIColor whiteColor] forState:UIControlStateNormal];
  _penBtn.backgroundColor = _canvas.drawing ? [UIColor colorWithRed:0.2 green:0.6 blue:0.3 alpha:1] : [UIColor clearColor];
}
- (void)togglePen { _canvas.drawing = !_canvas.drawing; [self refreshColor]; }
- (void)nextColor { _ci = (_ci + 1) % [_colors count]; [self refreshColor]; }
- (void)undo {
  // last added text label goes first if it is newer than the last stroke; keep it simple: strokes first, then labels
  if ([_canvas hasStrokes]) { [_canvas undo]; return; }
  for (NSInteger i = [_canvas.subviews count] - 1; i >= 0; i--) {
    UIView *v = [_canvas.subviews objectAtIndex:i];
    if (v.tag == 500) { [v removeFromSuperview]; return; }
  }
}

- (void)addText {
  _canvas.drawing = NO; [self refreshColor];
  UIAlertView *a = [[UIAlertView alloc] initWithTitle:WAT(@"Scrivi testo") message:nil delegate:self cancelButtonTitle:WAT(@"Annulla") otherButtonTitles:WAT(@"Aggiungi"), nil];
  a.alertViewStyle = UIAlertViewStylePlainTextInput;
  a.tag = 77;
  [a show];
}
- (void)alertView:(UIAlertView *)a clickedButtonAtIndex:(NSInteger)i {
  if (a.tag != 77 || i == a.cancelButtonIndex) return;
  NSString *t = [[a textFieldAtIndex:0].text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
  if (![t length]) return;
  UILabel *l = [[UILabel alloc] init];
  l.tag = 500;
  l.text = t; l.numberOfLines = 0;
  l.font = [UIFont boldSystemFontOfSize:28];
  l.textColor = [_colors objectAtIndex:_ci];
  l.backgroundColor = [UIColor clearColor];
  l.textAlignment = NSTextAlignmentCenter;
  l.shadowColor = (_ci == 6) ? [UIColor whiteColor] : [UIColor blackColor]; l.shadowOffset = CGSizeMake(0, 1);
  CGFloat maxW = _canvas.bounds.size.width - 40;
  CGSize sz = [t sizeWithFont:l.font constrainedToSize:CGSizeMake(maxW, 400) lineBreakMode:NSLineBreakByWordWrapping];
  l.frame = CGRectMake(0, 0, ceil(sz.width) + 8, ceil(sz.height) + 6);
  l.center = CGPointMake(_canvas.bounds.size.width / 2, _canvas.bounds.size.height / 2);
  l.userInteractionEnabled = YES;
  UIPanGestureRecognizer *pg = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(panText:)];
  [l addGestureRecognizer:pg];
  [_canvas addSubview:l];
}
- (void)panText:(UIPanGestureRecognizer *)g {
  UIView *v = g.view;
  CGPoint d = [g translationInView:_canvas];
  v.center = CGPointMake(v.center.x + d.x, v.center.y + d.y);
  [g setTranslation:CGPointZero inView:_canvas];
}

- (void)cancel { [self dismissViewControllerAnimated:YES completion:nil]; }
- (void)post {
  UIImage *img = [_canvas render];
  void (^cb)(UIImage *) = self.completion;
  [self dismissViewControllerAnimated:YES completion:^{ if (cb) cb(img); }];
}
@end

#pragma mark - Status story player

static const NSTimeInterval kStoryDuration = 5.0;

@interface StatusPlayerViewController () <UIAlertViewDelegate, UITextFieldDelegate>
@end

@implementation StatusPlayerViewController {
  NSArray *_items;
  NSInteger _idx;
  UIView *_stage;
  UIImageView *_cur;
  UIView *_bars;
  NSMutableArray *_fills;
  UILabel *_name, *_caption;
  UIButton *_close, *_trash;
  UIView *_rbar; UITextField *_rfield; CGFloat _kb; UIButton *_heart;
  NSTimer *_timer;
  NSDate *_started;
  NSTimeInterval _elapsed;
  BOOL _paused, _animating, _closing, _isVideo, _waiting;
  UIButton *_playBtn;
  NSMutableDictionary *_dl;                    // online statuses opened here: key -> UIImage (photo, memory only) or NSString (temporary video file)
  NSMutableSet *_dlBusy;
  UIActivityIndicatorView *_spinner;
}

- (id)initWithStatuses:(NSArray *)statuses startIndex:(NSUInteger)start {
  self = [super init];
  if (self) { _items = statuses; _idx = (NSInteger)start; self.modalTransitionStyle = UIModalTransitionStyleCrossDissolve; }
  return self;
}

- (BOOL)prefersStatusBarHidden { return YES; }

- (void)viewDidLoad {
  [super viewDidLoad];
  UIViewAutoresizing full = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
  self.view.backgroundColor = [UIColor blackColor];
  _stage = [[UIView alloc] initWithFrame:self.view.bounds]; _stage.autoresizingMask = full; _stage.clipsToBounds = YES;
  [self.view addSubview:_stage];
  _bars = [[UIView alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 40)];
  _bars.autoresizingMask = UIViewAutoresizingFlexibleWidth; _bars.userInteractionEnabled = NO;
  [self.view addSubview:_bars];
  _name = [[UILabel alloc] initWithFrame:CGRectMake(14, 18, self.view.bounds.size.width - 70, 24)];
  _name.autoresizingMask = UIViewAutoresizingFlexibleWidth; _name.backgroundColor = [UIColor clearColor];
  _name.textColor = [UIColor whiteColor]; _name.font = [UIFont boldSystemFontOfSize:15];
  _name.shadowColor = [UIColor blackColor]; _name.shadowOffset = CGSizeMake(0, 1);
  [self.view addSubview:_name];
  _caption = [[UILabel alloc] initWithFrame:CGRectZero]; _caption.numberOfLines = 0;
  _caption.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleTopMargin;
  _caption.backgroundColor = [UIColor colorWithWhite:0 alpha:0.55]; _caption.textColor = [UIColor whiteColor];
  _caption.textAlignment = NSTextAlignmentCenter; _caption.font = [UIFont systemFontOfSize:16];
  [self.view addSubview:_caption];
  _close = [UIButton buttonWithType:UIButtonTypeCustom];
  _close.frame = CGRectMake(self.view.bounds.size.width - 50, 10, 44, 44); _close.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
  [_close setTitle:@"\u2715" forState:UIControlStateNormal]; _close.titleLabel.font = [UIFont boldSystemFontOfSize:20];
  [_close addTarget:self action:@selector(finish) forControlEvents:UIControlEventTouchUpInside];
  [self.view addSubview:_close];
  _trash = [UIButton buttonWithType:UIButtonTypeCustom];
  _trash.frame = CGRectMake(self.view.bounds.size.width - 100, 10, 44, 44); _trash.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
  [_trash setImage:[WAUI trashIcon:24 color:[UIColor whiteColor]] forState:UIControlStateNormal];
  [_trash addTarget:self action:@selector(askDelete) forControlEvents:UIControlEventTouchUpInside];
  _trash.hidden = YES;
  [self.view addSubview:_trash];
  UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(tapped:)];
  [_stage addGestureRecognizer:tap];
  UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(held:)];
  lp.minimumPressDuration = 0.25; [_stage addGestureRecognizer:lp];
  _rbar = [[UIView alloc] initWithFrame:CGRectMake(0, self.view.bounds.size.height - 48, self.view.bounds.size.width, 48)];
  _rbar.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleTopMargin; _rbar.backgroundColor = [UIColor colorWithWhite:0 alpha:0.6];
  _rfield = [[UITextField alloc] initWithFrame:CGRectMake(10, 8, self.view.bounds.size.width - 136, 32)];
  _rfield.autoresizingMask = UIViewAutoresizingFlexibleWidth; _rfield.borderStyle = UITextBorderStyleRoundedRect; _rfield.placeholder = WAT(@"Rispondi allo stato\u2026");
  _rfield.font = [UIFont systemFontOfSize:15]; _rfield.returnKeyType = UIReturnKeySend; _rfield.delegate = self;
  [_rbar addSubview:_rfield];
  UIButton *sb = [UIButton buttonWithType:UIButtonTypeRoundedRect]; sb.frame = CGRectMake(self.view.bounds.size.width - 74, 8, 66, 32); sb.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
  [sb setTitle:WAT(@"Invia") forState:UIControlStateNormal]; [sb addTarget:self action:@selector(sendReply) forControlEvents:UIControlEventTouchUpInside];
  [_rbar addSubview:sb];
  _heart = [UIButton buttonWithType:UIButtonTypeCustom]; _heart.frame = CGRectMake(self.view.bounds.size.width - 120, 6, 40, 36); _heart.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
  _heart.titleLabel.font = [UIFont systemFontOfSize:24]; [_heart setTitle:@"\u2661" forState:UIControlStateNormal]; [_heart setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
  [_heart addTarget:self action:@selector(likeTapped) forControlEvents:UIControlEventTouchUpInside]; [_rbar addSubview:_heart];
  _rbar.hidden = YES;
  [self.view addSubview:_rbar];
  [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(kbChanged:) name:UIKeyboardWillChangeFrameNotification object:nil];
  [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(kbChanged:) name:UIKeyboardWillHideNotification object:nil];
  [self buildBars];
}

- (void)kbChanged:(NSNotification *)n {
  CGRect kf = [[[n userInfo] objectForKey:UIKeyboardFrameEndUserInfoKey] CGRectValue];
  kf = [self.view convertRect:[self.view.window convertRect:kf fromWindow:nil] fromView:nil];
  _kb = [[n name] isEqualToString:UIKeyboardWillHideNotification] ? 0 : MAX(0, self.view.bounds.size.height - kf.origin.y);
  [UIView animateWithDuration:0.25 animations:^{ [self layoutReply]; }];
}
- (void)layoutReply {
  CGFloat W = self.view.bounds.size.width, H = self.view.bounds.size.height;
  _rbar.frame = CGRectMake(0, H - 48 - _kb, W, 48);
  [self layoutCaption];
}
- (void)pauseTimer { if (!_paused) { _elapsed += [[NSDate date] timeIntervalSinceDate:_started ? _started : [NSDate date]]; _paused = YES; } }
- (void)resumeTimer { if (_paused) { _paused = NO; _started = [NSDate date]; } }
- (void)textFieldDidBeginEditing:(UITextField *)f { [self pauseTimer]; }
- (void)textFieldDidEndEditing:(UITextField *)f { if (![_rfield.text length]) [self resumeTimer]; }
static NSMutableSet *sLikedStatuses;
- (void)updateHeart {
  WAStatus *s = (_idx >= 0 && _idx < (NSInteger)[_items count]) ? [_items objectAtIndex:_idx] : nil;
  BOOL liked = s && [s.sid length] && [sLikedStatuses containsObject:s.sid];
  [_heart setTitle:(liked ? @"\u2665" : @"\u2661") forState:UIControlStateNormal];
  [_heart setTitleColor:(liked ? [UIColor colorWithRed:1 green:0.25 blue:0.35 alpha:1] : [UIColor whiteColor]) forState:UIControlStateNormal];
}
- (void)likeTapped {
  if (_idx < 0 || _idx >= (NSInteger)[_items count]) return;
  WAStatus *s = [_items objectAtIndex:_idx]; if (s.mine || ![s.sid length]) return;
  if (!sLikedStatuses) sLikedStatuses = [NSMutableSet set];
  BOOL was = [sLikedStatuses containsObject:s.sid];
  if (![[WAPairing live] sendStatusLike:(was ? @"" : @"\u2764\ufe0f") statusId:s.sid author:s.phone]) { [WAUI alert:WAT(@"Non sei collegato: riprova tra poco.")]; return; }
  if (was) [sLikedStatuses removeObject:s.sid]; else [sLikedStatuses addObject:s.sid];
  [self updateHeart];
}
- (BOOL)textFieldShouldReturn:(UITextField *)f { [self sendReply]; return NO; }
- (void)sendReply {
  NSString *t = [_rfield.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
  if (![t length] || _idx < 0 || _idx >= (NSInteger)[_items count]) return;
  WAStatus *s = [_items objectAtIndex:_idx];
  if (s.mine || ![s.phone length] || ![s.sid length]) { [WAUI alert:WAT(@"Questo stato non pu\u00f2 ricevere risposte (mancano i dati del mittente: ricevi uno stato nuovo).")]; return; }
  WAChat *c = [[WAStore shared] chatForPhone:s.phone create:YES];
  WAMessage *m = [WAMessage text:t outgoing:YES];
  m.replyName = WAT(@"Stato"); m.replyText = [s.caption length] ? s.caption : WAT(@"Foto"); m.replyId = s.sid; m.replyParticipant = s.phone; m.replyStatus = YES; m.replyFromMe = NO;
  [[WAConnection shared] sendMessage:m inChat:c];
  _rfield.text = @""; [_rfield resignFirstResponder]; [self resumeTimer];
  _rfield.placeholder = WAT(@"Risposta inviata \u2713");
}

- (void)buildBars {

  [[_bars subviews] makeObjectsPerformSelector:@selector(removeFromSuperview)];
  _fills = [NSMutableArray array];
  NSUInteger n = [_items count]; CGFloat W = _bars.bounds.size.width, gap = 4, m = 8;
  CGFloat bw = (W - 2 * m - gap * (n - 1)) / (n ? n : 1), y = 8;
  for (NSUInteger i = 0; i < n; i++) {
    UIView *track = [[UIView alloc] initWithFrame:CGRectMake(m + i * (bw + gap), y, bw, 3)];
    track.backgroundColor = [UIColor colorWithWhite:1 alpha:0.35]; track.layer.cornerRadius = 1.5; track.clipsToBounds = YES;
    track.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    UIView *fill = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 0, 3)]; fill.backgroundColor = [UIColor whiteColor];
    [track addSubview:fill]; [_bars addSubview:track]; [_fills addObject:fill];
  }
}

- (void)viewDidLayoutSubviews {
  [super viewDidLayoutSubviews];
  CGFloat W = _bars.bounds.size.width, gap = 4, m = 8; NSUInteger n = [_items count];
  CGFloat bw = (W - 2 * m - gap * (n - 1)) / (n ? n : 1);
  for (NSUInteger i = 0; i < n; i++) {
    UIView *fill = [_fills objectAtIndex:i]; UIView *track = [fill superview];
    track.frame = CGRectMake(m + i * (bw + gap), 8, bw, 3);
    CGFloat p = (NSInteger)i < _idx ? 1 : ((NSInteger)i == _idx ? [self progress] : 0);
    fill.frame = CGRectMake(0, 0, bw * p, 3);
  }
  [self layoutCaption];
  _cur.frame = _stage.bounds;
}

- (void)layoutCaption {
  CGFloat W = self.view.bounds.size.width, H = self.view.bounds.size.height;
  if (![_caption.text length]) { _caption.frame = CGRectMake(0, H, W, 0); return; }
  CGSize sz = [_caption.text sizeWithFont:_caption.font constrainedToSize:CGSizeMake(W - 32, 200)];
  CGFloat h = sz.height + 24, rb = _rbar.hidden ? 0 : 48 + _kb; _caption.frame = CGRectMake(0, H - h - rb, W, h);
}

- (CGFloat)progress {
  NSTimeInterval t = _elapsed + (_paused || !_started ? 0 : [[NSDate date] timeIntervalSinceDate:_started]);
  CGFloat p = (CGFloat)(t / kStoryDuration); return p < 0 ? 0 : (p > 1 ? 1 : p);
}

// ---- online statuses: the photo or video is fetched when it is opened, kept in memory / a temporary file, and dropped when the viewer closes
- (NSString *)keyFor:(WAStatus *)s { return [s.sid length] ? s.sid : [NSString stringWithFormat:@"%p", s]; }
- (BOOL)isOnline:(WAStatus *)s { return [s.mediaInfo count] > 0 && ![s.videoPath length]; }
- (BOOL)onlineVideo:(WAStatus *)s { return [self isOnline:s] && [[s.mediaInfo objectForKey:@"kind"] isEqualToString:@"video"]; }
- (void)cleanTemp {
  for (id v in [_dl allValues]) if ([v isKindOfClass:[NSString class]]) [[NSFileManager defaultManager] removeItemAtPath:v error:NULL];
  [_dl removeAllObjects];
}
- (void)fetchOnline:(WAStatus *)s index:(NSInteger)i {
  if (!_dl) { _dl = [NSMutableDictionary dictionary]; _dlBusy = [NSMutableSet set]; }
  NSString *k = [self keyFor:s]; if ([_dl objectForKey:k] || [_dlBusy containsObject:k]) return;
  [_dlBusy addObject:k]; BOOL vid = [self onlineVideo:s];
  [WAMedia download:s.mediaInfo completion:^(NSData *plain, NSString *err) {
    [self->_dlBusy removeObject:k];
    if (self->_closing) return;
    id res = nil;
    if ([plain length]) {
      if (vid) {
        NSString *fp = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"walegacy_status_%.0f_%u.mp4", [[NSDate date] timeIntervalSince1970] * 1000, arc4random() % 1000]];
        if ([plain writeToFile:fp atomically:YES]) res = fp;
      } else res = [WAMedia scaledImageWithData:plain maxSide:WAPhotoSide()];
    }
    if (!res) { if (self->_idx == i) [self onlineFailed:i]; return; }
    [self->_dl setObject:res forKey:k];
    if (self->_idx == i) [self onlineReady];
  }];
}
- (void)onlineReady {
  WAStatus *s = (_idx >= 0 && _idx < (NSInteger)[_items count]) ? [_items objectAtIndex:_idx] : nil; if (!s) return;
  id res = [_dl objectForKey:[self keyFor:s]];
  _waiting = NO; [_spinner stopAnimating];
  if ([res isKindOfClass:[UIImage class]]) _cur.image = res;
  _elapsed = 0; _started = [NSDate date];                    // the 5 seconds start when the photo is really there
  if (_isVideo) [self autoPlay];
}
- (void)onlineFailed:(NSInteger)i {
  _waiting = NO; [_spinner stopAnimating];
  _caption.text = WAT(@"Stato non disponibile"); [self layoutCaption];
  [self performSelector:@selector(skipFailed:) withObject:[NSNumber numberWithInteger:i] afterDelay:1.4];
}
- (void)skipFailed:(NSNumber *)n { if (!_closing && _idx == [n integerValue]) [self showIndex:_idx + 1 direction:1]; }
- (void)autoPlay { if (_closing || !_isVideo || self.presentedViewController) return; [self playVideo]; }

- (UIImageView *)imageViewFor:(WAStatus *)s {
  UIImageView *v = [[UIImageView alloc] initWithFrame:_stage.bounds];
  v.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
  id full = [_dl objectForKey:[self keyFor:s]];
  v.contentMode = UIViewContentModeScaleAspectFit; v.image = [full isKindOfClass:[UIImage class]] ? full : s.image; return v;
}

- (void)viewDidAppear:(BOOL)animated {
  [super viewDidAppear:animated];
  if (!_cur) [self showIndex:_idx direction:0];
}

// direction: 0 = first appearance, 1 = from the right (next), -1 = from the left (previous)
- (void)showIndex:(NSInteger)i direction:(int)dir {
  if (i < 0) i = 0;
  if (i >= (NSInteger)[_items count]) { [self finish]; return; }
  _idx = i;
  WAStatus *s = [_items objectAtIndex:i]; s.viewed = YES;
  _name.text = [NSString stringWithFormat:@"%@  \u2022  %@", s.mine ? WAT(@"Il tuo status") : s.name, [self ago:s.date]];
  _caption.text = s.caption; [self layoutCaption];
  _trash.hidden = !s.mine; _rbar.hidden = s.mine; _rfield.placeholder = WAT(@"Rispondi allo stato\u2026"); [self layoutCaption]; [self updateHeart];
  _elapsed = 0; _started = nil; [_timer invalidate]; _timer = nil;
  _isVideo = [s.videoPath length] > 0 || [self onlineVideo:s];
  [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(autoPlay) object:nil];
  _waiting = NO;
  if (!_spinner) { _spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhiteLarge]; _spinner.hidesWhenStopped = YES; _spinner.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin | UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleBottomMargin; [self.view addSubview:_spinner]; }
  _spinner.center = CGPointMake(self.view.bounds.size.width / 2, self.view.bounds.size.height / 2); [self.view bringSubviewToFront:_spinner]; [_spinner stopAnimating];
  if ([self isOnline:s] && ![_dl objectForKey:[self keyFor:s]]) { _waiting = YES; [_spinner startAnimating]; [self fetchOnline:s index:i]; }
  if (!_playBtn) {
    _playBtn = [UIButton buttonWithType:UIButtonTypeCustom]; _playBtn.frame = CGRectMake(0, 0, 84, 84);
    _playBtn.backgroundColor = [UIColor colorWithWhite:0 alpha:0.55]; _playBtn.layer.cornerRadius = 42; _playBtn.layer.borderWidth = 2.5; _playBtn.layer.borderColor = [UIColor whiteColor].CGColor;
    CAShapeLayer *tri = [CAShapeLayer layer]; UIBezierPath *bp = [UIBezierPath bezierPath];
    [bp moveToPoint:CGPointMake(33, 24)]; [bp addLineToPoint:CGPointMake(33, 60)]; [bp addLineToPoint:CGPointMake(64, 42)]; [bp closePath];
    tri.path = bp.CGPath; tri.fillColor = [UIColor whiteColor].CGColor; [_playBtn.layer addSublayer:tri];
    _playBtn.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin | UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleBottomMargin;
    [_playBtn addTarget:self action:@selector(playVideo) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:_playBtn];
  }
  _playBtn.center = CGPointMake(self.view.bounds.size.width / 2, self.view.bounds.size.height / 2); _playBtn.hidden = !_isVideo || _waiting; [self.view bringSubviewToFront:_playBtn];
  if (_isVideo && !_waiting) [self performSelector:@selector(autoPlay) withObject:nil afterDelay:(dir == 0 ? 0.4 : 0.7)];      // a video starts by itself
  NSUInteger k;
  for (k = 0; k < [_fills count]; k++) { UIView *f = [_fills objectAtIndex:k]; CGRect fr = f.frame; fr.size.width = (NSInteger)k < i ? [f superview].bounds.size.width : 0; f.frame = fr; }
  UIImageView *next = [self imageViewFor:s]; UIImageView *old = _cur; CGFloat W = _stage.bounds.size.width;
  [_stage insertSubview:next atIndex:0]; _cur = next;
  if (dir == 0 || !old) { [self startTimer]; return; }
  _animating = YES;
  CGRect nf = next.frame; nf.origin.x = dir * W; next.frame = nf;
  [UIView animateWithDuration:0.32 delay:0 options:UIViewAnimationOptionCurveEaseInOut animations:^{
    next.frame = self->_stage.bounds;
    CGRect of = old.frame; of.origin.x = -dir * W * 0.4; old.frame = of; old.alpha = 0.3;
  } completion:^(BOOL f) { [old removeFromSuperview]; self->_animating = NO; [self startTimer]; }];
}

- (NSString *)ago:(NSDate *)d {
  int m = (int)([[NSDate date] timeIntervalSinceDate:d] / 60);
  if (m < 1) return WAT(@"Adesso"); if (m < 60) return [NSString stringWithFormat:WAT(@"%d min fa"), m];
  return [NSString stringWithFormat:WAT(@"%d h fa"), m / 60];
}

- (void)startTimer {
  [_timer invalidate]; _started = [NSDate date];
  _timer = [NSTimer scheduledTimerWithTimeInterval:1.0 / 30 target:self selector:@selector(tick) userInfo:nil repeats:YES];
}

- (void)playVideo {
  WAStatus *s = (_idx >= 0 && _idx < (NSInteger)[_items count]) ? [_items objectAtIndex:_idx] : nil;
  NSString *vp = [s.videoPath length] ? s.videoPath : nil;
  if (!vp && s) { id d = [_dl objectForKey:[self keyFor:s]]; if ([d isKindOfClass:[NSString class]]) vp = d; }
  if (![vp length] || self.presentedViewController) return;
  MPMoviePlayerViewController *mv = [[MPMoviePlayerViewController alloc] initWithContentURL:[NSURL fileURLWithPath:vp]];
  [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(videoDone:) name:MPMoviePlayerPlaybackDidFinishNotification object:mv.moviePlayer];
  [self presentMoviePlayerViewControllerAnimated:mv];
}
- (void)videoDone:(NSNotification *)n {
  [[NSNotificationCenter defaultCenter] removeObserver:self name:MPMoviePlayerPlaybackDidFinishNotification object:n.object];
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (!_closing) [self showIndex:_idx + 1 direction:1]; });
}

- (void)tick {
  if (_isVideo || _waiting) return;
  if (_paused || _animating || _idx >= (NSInteger)[_fills count]) return;
  CGFloat p = [self progress]; UIView *f = [_fills objectAtIndex:_idx];
  CGRect fr = f.frame; fr.size.width = [f superview].bounds.size.width * p; f.frame = fr;
  if (p >= 1) { [_timer invalidate]; _timer = nil; [self showIndex:_idx + 1 direction:1]; }
}

- (void)tapped:(UITapGestureRecognizer *)g {
  if (_animating) return;
  CGPoint pt = [g locationInView:self.view];
  if (pt.x > self.view.bounds.size.width * 0.33) [self showIndex:_idx + 1 direction:1];
  else if (_idx > 0) [self showIndex:_idx - 1 direction:-1];
  else [self showIndex:0 direction:0];
}

- (void)held:(UILongPressGestureRecognizer *)g {
  if (g.state == UIGestureRecognizerStateBegan) { _elapsed += [[NSDate date] timeIntervalSinceDate:_started ? _started : [NSDate date]]; _paused = YES; }
  else if (g.state == UIGestureRecognizerStateEnded || g.state == UIGestureRecognizerStateCancelled) { _paused = NO; _started = [NSDate date]; }
}

- (void)askDelete {
  if (_idx < 0 || _idx >= (NSInteger)[_items count]) return;
  _paused = YES; _elapsed += [[NSDate date] timeIntervalSinceDate:_started ? _started : [NSDate date]];
  UIAlertView *a = [[UIAlertView alloc] initWithTitle:WAT(@"Eliminare questo status?") message:nil delegate:self cancelButtonTitle:WAT(@"Annulla") otherButtonTitles:WAT(@"Elimina"), nil];
  [a show];
}
- (void)alertView:(UIAlertView *)a clickedButtonAtIndex:(NSInteger)i {
  if (i == a.cancelButtonIndex) { _paused = NO; _started = [NSDate date]; return; }
  [[WAStatusStore shared] deleteStatus:[_items objectAtIndex:_idx]];
  [self finish];
}

- (void)finish {
  if (_closing) return; _closing = YES;
  [_timer invalidate]; _timer = nil;
  [NSObject cancelPreviousPerformRequestsWithTarget:self];
  [self cleanTemp];                                              // online statuses leave nothing on the device
  [self dismissViewControllerAnimated:YES completion:nil];
}
- (void)dealloc { [_timer invalidate]; [self cleanTemp]; [[NSNotificationCenter defaultCenter] removeObserver:self]; }
@end

#pragma mark - sticker tray

@interface WAStickerPickerViewController () <UIActionSheetDelegate>
@end

// Deleting a sticker from the tray only hides it (by content hash): the same files are what the chats show, so they must stay on disk.
static NSMutableSet *WAHiddenStickers(void) { NSArray *a = [[NSUserDefaults standardUserDefaults] arrayForKey:@"hiddenStickers"]; return a ? [NSMutableSet setWithArray:a] : [NSMutableSet set]; }
static void WASaveHiddenStickers(NSSet *s) { [[NSUserDefaults standardUserDefaults] setObject:[s allObjects] forKey:@"hiddenStickers"]; [[NSUserDefaults standardUserDefaults] synchronize]; }

@implementation WAStickerPickerViewController {
  UIScrollView *_sv; NSMutableArray *_items; UILabel *_empty;
  BOOL _editing; NSInteger _pendingDel;
}
@synthesize completion;

- (void)viewDidLoad {
  [super viewDidLoad];
  self.title = WAT(@"Sticker");
  self.view.backgroundColor = [UIColor colorWithWhite:0.93f alpha:1];
  self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:WAT(@"Annulla") style:UIBarButtonItemStyleBordered target:self action:@selector(close)];
  self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:WAT(@"Modifica") style:UIBarButtonItemStyleBordered target:self action:@selector(editTapped)];
  _sv = [[UIScrollView alloc] initWithFrame:self.view.bounds]; _sv.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight; _sv.alwaysBounceVertical = YES;
  [self.view addSubview:_sv];
  _empty = [[UILabel alloc] initWithFrame:CGRectMake(24, 60, 272, 120)]; _empty.numberOfLines = 0; _empty.textAlignment = NSTextAlignmentCenter; _empty.backgroundColor = [UIColor clearColor];
  _empty.textColor = [UIColor grayColor]; _empty.font = [UIFont systemFontOfSize:15]; _empty.hidden = YES;
  _empty.text = WAT(@"Nessuno sticker salvato. Gli sticker che ricevi da ora compaiono qui e puoi inviarli.");
  [_sv addSubview:_empty];
  [self load];
}
- (void)close { [self dismissViewControllerAnimated:YES completion:nil]; }

- (void)load {
  NSString *dir = [WASettings documentsPath]; NSFileManager *fm = [NSFileManager defaultManager];
  NSMutableDictionary *best = [NSMutableDictionary dictionary];                       // stem -> raw path (.stk preferred over .webp)
  for (NSString *f in [fm contentsOfDirectoryAtPath:dir error:nil]) {
    NSString *ext = [f pathExtension];
    if (!([ext isEqualToString:@"stk"] || [ext isEqualToString:@"webp"])) continue;
    NSString *stem = [f stringByDeletingPathExtension];
    if ([best objectForKey:stem] && ![ext isEqualToString:@"stk"]) continue;
    [best setObject:[dir stringByAppendingPathComponent:f] forKey:stem];
  }
  NSMutableArray *rows = [NSMutableArray array];
  for (NSString *stem in best) {
    NSString *png = [dir stringByAppendingPathComponent:[stem stringByAppendingPathExtension:@"png"]];
    if (![fm fileExistsAtPath:png]) continue;
    NSDate *d = [[fm attributesOfItemAtPath:png error:nil] fileModificationDate]; if (!d) d = [NSDate distantPast];
    [rows addObject:[NSArray arrayWithObjects:d, [best objectForKey:stem], png, nil]];
  }
  [rows sortUsingComparator:^NSComparisonResult(id a, id b) { return [[b objectAtIndex:0] compare:[a objectAtIndex:0]]; }];
  { NSMutableSet *seen = [NSMutableSet set]; NSMutableArray *uniq = [NSMutableArray array]; NSSet *hidden = WAHiddenStickers();            // same sticker received or sent many times: show it once
    for (NSArray *r in rows) {
      NSData *raw = [NSData dataWithContentsOfFile:[r objectAtIndex:1]]; if (!raw) continue;
      unsigned char h[CC_MD5_DIGEST_LENGTH]; CC_MD5([raw bytes], (CC_LONG)[raw length], h);
      NSString *key = [[NSData dataWithBytes:h length:CC_MD5_DIGEST_LENGTH] description];
      if ([seen containsObject:key] || [hidden containsObject:key]) continue; [seen addObject:key]; [uniq addObject:[NSArray arrayWithObjects:[r objectAtIndex:0], [r objectAtIndex:1], [r objectAtIndex:2], key, nil]];
      if ([uniq count] >= 150) break;
    }
    rows = uniq; }
  if ([rows count] > 150) [rows removeObjectsInRange:NSMakeRange(150, [rows count] - 150)];
  _items = rows; _empty.hidden = [rows count] > 0;
}

- (void)viewDidLayoutSubviews {
  [super viewDidLayoutSubviews];
  CGFloat W = self.view.bounds.size.width; int cols = MAX(3, (int)(W / 90)); CGFloat gap = 8, cell = floorf((W - gap * (cols + 1)) / cols);
  for (UIView *v in [_sv.subviews copy]) if ([v isKindOfClass:[UIButton class]]) [v removeFromSuperview];
  NSUInteger i;
  for (i = 0; i < [_items count]; i++) {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom]; b.tag = (NSInteger)i;
    b.frame = CGRectMake(gap + (i % cols) * (cell + gap), gap + (i / cols) * (cell + gap), cell, cell);
    b.backgroundColor = [UIColor whiteColor]; b.layer.cornerRadius = 8; b.clipsToBounds = YES;
    UIImage *im = [UIImage imageWithContentsOfFile:[[_items objectAtIndex:i] objectAtIndex:2]];
    [b setImage:im forState:UIControlStateNormal]; b.imageView.contentMode = UIViewContentModeScaleAspectFit; b.imageEdgeInsets = UIEdgeInsetsMake(4, 4, 4, 4);
    [b addTarget:self action:@selector(chose:) forControlEvents:UIControlEventTouchUpInside];
    UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(longPressed:)]; lp.minimumPressDuration = 0.6; [b addGestureRecognizer:lp];
    if (_editing) {                                                            // red cross on every sticker: a tap removes it
      UILabel *x = [[UILabel alloc] initWithFrame:CGRectMake(cell - 24, 2, 22, 22)]; x.text = @"\u00d7"; x.textAlignment = NSTextAlignmentCenter; x.font = [UIFont boldSystemFontOfSize:19];
      x.textColor = [UIColor whiteColor]; x.backgroundColor = [UIColor colorWithRed:0.85 green:0.15 blue:0.12 alpha:1]; x.layer.cornerRadius = 11; x.layer.borderWidth = 1.5; x.layer.borderColor = [UIColor whiteColor].CGColor; x.userInteractionEnabled = NO;
      [b addSubview:x];
    }
    [_sv addSubview:b];
  }
  { CGFloat ew = MIN(W - 48, 340); _empty.frame = CGRectMake(floorf((W - ew) / 2), 60, ew, 120); }      // empty-state text centred whatever the width (it sat off to the left on the iPad sheet)
  _sv.contentSize = CGSizeMake(W, gap + ((_items.count + cols - 1) / cols) * (cell + gap));
}

- (void)editTapped {
  if (_editing) { _editing = NO; self.navigationItem.rightBarButtonItem.title = WAT(@"Modifica"); [self.view setNeedsLayout]; return; }
  UIActionSheet *as = [[UIActionSheet alloc] initWithTitle:nil delegate:self cancelButtonTitle:nil destructiveButtonTitle:nil otherButtonTitles:nil];
  [as addButtonWithTitle:WAT(@"Elimina sticker")]; [as addButtonWithTitle:WAT(@"Ripristina eliminati")];
  as.cancelButtonIndex = [as addButtonWithTitle:WAT(@"Annulla")]; as.tag = 7300; [as showInView:self.view];
}
- (void)longPressed:(UILongPressGestureRecognizer *)g {
  if (g.state != UIGestureRecognizerStateBegan) return;
  _pendingDel = g.view.tag;
  UIActionSheet *as = [[UIActionSheet alloc] initWithTitle:nil delegate:self cancelButtonTitle:nil destructiveButtonTitle:WAT(@"Elimina sticker") otherButtonTitles:nil];
  as.cancelButtonIndex = [as addButtonWithTitle:WAT(@"Annulla")]; as.tag = 7301; [as showInView:self.view];
}
- (void)actionSheet:(UIActionSheet *)as clickedButtonAtIndex:(NSInteger)i {
  if (i == as.cancelButtonIndex) return;
  if (as.tag == 7301) { [self deleteStickerAt:_pendingDel]; return; }
  if (i == 0) { _editing = YES; self.navigationItem.rightBarButtonItem.title = WAT(@"Fine"); [self.view setNeedsLayout]; }
  else { WASaveHiddenStickers([NSSet set]); [self load]; [self.view setNeedsLayout]; }
}
- (void)deleteStickerAt:(NSInteger)i {
  if (i < 0 || i >= (NSInteger)[_items count]) return;
  NSMutableSet *h = WAHiddenStickers(); [h addObject:[[_items objectAtIndex:i] objectAtIndex:3]]; WASaveHiddenStickers(h);
  [_items removeObjectAtIndex:i]; _empty.hidden = [_items count] > 0; [self.view setNeedsLayout];
}
- (void)chose:(UIButton *)b {
  if (_editing) { [self deleteStickerAt:b.tag]; return; }
  if (b.tag < 0 || b.tag >= (NSInteger)[_items count]) return;
  NSArray *it = [_items objectAtIndex:b.tag]; NSString *raw = [it objectAtIndex:1], *png = [it objectAtIndex:2];
  void (^cb)(NSString *, NSString *) = self.completion;
  [self dismissViewControllerAnimated:YES completion:^{ if (cb) cb(raw, png); }];
}
@end

#pragma mark - photo crop

@interface WAPhotoCropOverlay : UIView
@property (nonatomic, assign) CGRect crop, limit;
@end
@implementation WAPhotoCropOverlay {
  int _mode;                 // 0 none, 1 move, 2..5 corners (TL, TR, BL, BR), 6..9 sides (L, R, T, B)
  CGRect _start; CGPoint _touch0;
}
- (id)initWithFrame:(CGRect)f {
  self = [super initWithFrame:f];
  if (self) { self.backgroundColor = [UIColor clearColor]; self.opaque = NO; self.multipleTouchEnabled = NO;
    self.userInteractionEnabled = YES; }
  return self;
}
- (void)setCrop:(CGRect)c { _crop = c; [self setNeedsDisplay]; }
- (void)drawRect:(CGRect)r {
  CGContextRef g = UIGraphicsGetCurrentContext();
  [[UIColor colorWithWhite:0 alpha:0.55] setFill];
  UIRectFill(CGRectMake(0, 0, self.bounds.size.width, _crop.origin.y));
  UIRectFill(CGRectMake(0, CGRectGetMaxY(_crop), self.bounds.size.width, self.bounds.size.height - CGRectGetMaxY(_crop)));
  UIRectFill(CGRectMake(0, _crop.origin.y, _crop.origin.x, _crop.size.height));
  UIRectFill(CGRectMake(CGRectGetMaxX(_crop), _crop.origin.y, self.bounds.size.width - CGRectGetMaxX(_crop), _crop.size.height));
  [[UIColor whiteColor] setStroke]; CGContextSetLineWidth(g, 1);
  CGContextStrokeRect(g, CGRectInset(_crop, 0.5, 0.5));
  [[UIColor colorWithWhite:1 alpha:0.35] setStroke];
  for (int i = 1; i < 3; i++) {
    CGFloat x = _crop.origin.x + _crop.size.width * i / 3, y = _crop.origin.y + _crop.size.height * i / 3;
    CGContextMoveToPoint(g, x, _crop.origin.y); CGContextAddLineToPoint(g, x, CGRectGetMaxY(_crop));
    CGContextMoveToPoint(g, _crop.origin.x, y); CGContextAddLineToPoint(g, CGRectGetMaxX(_crop), y);
  }
  CGContextStrokePath(g);
  [[UIColor whiteColor] setFill];
  CGPoint cs[4] = { _crop.origin, CGPointMake(CGRectGetMaxX(_crop), _crop.origin.y), CGPointMake(_crop.origin.x, CGRectGetMaxY(_crop)), CGPointMake(CGRectGetMaxX(_crop), CGRectGetMaxY(_crop)) };
  for (int i = 0; i < 4; i++) { CGContextFillEllipseInRect(g, CGRectMake(cs[i].x - 11, cs[i].y - 11, 22, 22)); }
  CGFloat mx = CGRectGetMidX(_crop), my = CGRectGetMidY(_crop);
  CGContextFillRect(g, CGRectMake(mx - 14, _crop.origin.y - 2, 28, 5)); CGContextFillRect(g, CGRectMake(mx - 14, CGRectGetMaxY(_crop) - 3, 28, 5));
  CGContextFillRect(g, CGRectMake(_crop.origin.x - 2, my - 14, 5, 28)); CGContextFillRect(g, CGRectMake(CGRectGetMaxX(_crop) - 3, my - 14, 5, 28));
}
// Touches are handled directly (no gesture threshold): the handle under the finger moves at once.
- (void)touchesBegan:(NSSet *)touches withEvent:(UIEvent *)event {
  CGPoint start = [[touches anyObject] locationInView:self];
  _touch0 = start;
  CGPoint cs[4] = { _crop.origin, CGPointMake(CGRectGetMaxX(_crop), _crop.origin.y), CGPointMake(_crop.origin.x, CGRectGetMaxY(_crop)), CGPointMake(CGRectGetMaxX(_crop), CGRectGetMaxY(_crop)) };
  _mode = 0; CGFloat best = 64;
  for (int i = 0; i < 4; i++) { CGFloat d = hypotf(start.x - cs[i].x, start.y - cs[i].y); if (d < best) { best = d; _mode = 2 + i; } }
  if (!_mode) {                                      // the four sides can be dragged too
    CGFloat e = 34, dl = fabsf(start.x - CGRectGetMinX(_crop)), dr = fabsf(start.x - CGRectGetMaxX(_crop)), dt = fabsf(start.y - CGRectGetMinY(_crop)), db = fabsf(start.y - CGRectGetMaxY(_crop));
    BOOL inX = start.x > CGRectGetMinX(_crop) - e && start.x < CGRectGetMaxX(_crop) + e, inY = start.y > CGRectGetMinY(_crop) - e && start.y < CGRectGetMaxY(_crop) + e;
    CGFloat m = e;
    if (inY && dl < m) { m = dl; _mode = 6; }
    if (inY && dr < m) { m = dr; _mode = 7; }
    if (inX && dt < m) { m = dt; _mode = 8; }
    if (inX && db < m) { m = db; _mode = 9; }
  }
  if (!_mode && CGRectContainsPoint(_crop, start)) _mode = 1;
  _start = _crop;
}
- (void)touchesMoved:(NSSet *)touches withEvent:(UIEvent *)event {
  if (!_mode) return;
  CGPoint pt = [[touches anyObject] locationInView:self], t = CGPointMake(pt.x - _touch0.x, pt.y - _touch0.y);
  CGRect c = _start, L = _limit; const CGFloat MINS = 48;
  CGFloat l = CGRectGetMinX(c), r = CGRectGetMaxX(c), tp = CGRectGetMinY(c), b = CGRectGetMaxY(c);
  if (_mode == 1) {
    c.origin.x = MAX(L.origin.x, MIN(CGRectGetMaxX(L) - c.size.width, c.origin.x + t.x));
    c.origin.y = MAX(L.origin.y, MIN(CGRectGetMaxY(L) - c.size.height, c.origin.y + t.y));
  } else {
    BOOL moveL = (_mode == 2 || _mode == 4 || _mode == 6), moveR = (_mode == 3 || _mode == 5 || _mode == 7), moveT = (_mode == 2 || _mode == 3 || _mode == 8), moveB = (_mode == 4 || _mode == 5 || _mode == 9);
    if (moveL) l = MAX(L.origin.x, MIN(r - MINS, l + t.x));
    if (moveR) r = MIN(CGRectGetMaxX(L), MAX(l + MINS, r + t.x));
    if (moveT) tp = MAX(L.origin.y, MIN(b - MINS, tp + t.y));
    if (moveB) b = MIN(CGRectGetMaxY(L), MAX(tp + MINS, b + t.y));
    c = CGRectMake(l, tp, r - l, b - tp);
  }
  self.crop = c;
}
- (void)touchesEnded:(NSSet *)touches withEvent:(UIEvent *)event { _mode = 0; }
- (void)touchesCancelled:(NSSet *)touches withEvent:(UIEvent *)event { _mode = 0; }
@end

@implementation WAPhotoCropViewController {
  UIImage *_img; UIImageView *_iv; WAPhotoCropOverlay *_ov; void (^_done)(UIImage *); CGSize _laidOut; UIButton *_reset;
}
- (id)initWithImage:(UIImage *)img done:(void (^)(UIImage *))done {
  self = [super init];
  if (self) { _img = img; _done = [done copy]; self.title = WAT(@"Ritaglia"); }
  return self;
}
- (void)viewDidLoad {
  [super viewDidLoad];
  self.view.backgroundColor = [UIColor blackColor];
  _iv = [[UIImageView alloc] initWithImage:_img]; _iv.contentMode = UIViewContentModeScaleAspectFit; [self.view addSubview:_iv];
  _ov = [[WAPhotoCropOverlay alloc] initWithFrame:self.view.bounds]; [self.view addSubview:_ov];
  self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:WAT(@"Annulla") style:UIBarButtonItemStyleBordered target:self action:@selector(cancelTapped)];
  self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:WAT(@"Invia") style:UIBarButtonItemStyleDone target:self action:@selector(sendTapped)];
  _reset = [UIButton buttonWithType:UIButtonTypeRoundedRect];
  [_reset setTitle:WAT(@"Reimposta") forState:UIControlStateNormal];
  [_reset addTarget:self action:@selector(resetTapped) forControlEvents:UIControlEventTouchUpInside];
  [self.view addSubview:_reset];
}
- (void)resetTapped { _ov.crop = _ov.limit; }                       // back to the whole photo
- (void)viewDidLayoutSubviews {
  [super viewDidLayoutSubviews];
  CGRect B = self.view.bounds; if (B.size.width < 10) return;
  CGRect A = CGRectMake(26, 30, B.size.width - 52, B.size.height - 30 - 70);     // margins all around: a handle on the very edge of the screen (or under the bar) cannot be grabbed
  _iv.frame = B; _ov.frame = B;
  _reset.frame = CGRectMake((B.size.width - 120) / 2, B.size.height - 52, 120, 38); [self.view bringSubviewToFront:_reset];
  CGSize is = _img.size; CGFloat sc = MIN(A.size.width / is.width, A.size.height / is.height);
  CGRect fit = CGRectMake(A.origin.x + (A.size.width - is.width * sc) / 2, A.origin.y + (A.size.height - is.height * sc) / 2, is.width * sc, is.height * sc);
  _iv.frame = fit;
  _ov.limit = fit;
  if (!CGSizeEqualToSize(_laidOut, B.size)) { _laidOut = B.size; _ov.crop = fit; }     // the crop starts on the whole photo; drag the corners or the sides inward
}
- (void)cancelTapped { void (^d)(UIImage *) = _done; _done = nil; [self dismissViewControllerAnimated:YES completion:^{ if (d) d(nil); }]; }
- (void)sendTapped {
  CGRect fit = _ov.limit, c = _ov.crop; CGFloat s = _img.size.width / fit.size.width;
  CGRect r = CGRectMake((c.origin.x - fit.origin.x) * s, (c.origin.y - fit.origin.y) * s, c.size.width * s, c.size.height * s);
  UIImage *out = nil;
  @autoreleasepool {
    UIGraphicsBeginImageContextWithOptions(r.size, YES, 1.0);
    [_img drawInRect:CGRectMake(-r.origin.x, -r.origin.y, _img.size.width, _img.size.height)];     // drawing also applies the photo's orientation
    out = UIGraphicsGetImageFromCurrentImageContext(); UIGraphicsEndImageContext();
  }
  void (^d)(UIImage *) = _done; _done = nil;
  [self dismissViewControllerAnimated:YES completion:^{ if (d) d(out ? out : _img); }];
}
@end
