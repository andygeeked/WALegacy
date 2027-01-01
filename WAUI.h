// Copyright (c) 2026 AndyOldTech (andygeeked). All Rights Reserved.
#import <UIKit/UIKit.h>
#import "WAModels.h"

#define WA_RGB(r,g,b) [UIColor colorWithRed:(r)/255.0 green:(g)/255.0 blue:(b)/255.0 alpha:1.0]

// Runtime translation: looks the (English or Italian) source text up in lang_xx.plist for the iPhone language.
FOUNDATION_EXPORT NSString *WAT(NSString *s);

@interface WAUI : NSObject
+ (UIColor *)navTint;
+ (BOOL)flatTheme;                       // "iOS 7" look chosen by the user (white flat bars, light lists); off = classic iOS 6
+ (void)setFlatTheme:(BOOL)on;           // saves the choice and re-styles the bars that already exist
+ (BOOL)darkTheme;                              // iOS 7 theme in its dark version
+ (int)themeMode;                               // 0 = iOS 6, 1 = iOS 7 light, 2 = iOS 7 dark
+ (void)setThemeMode:(int)m;                    // saves the choice (applied when the app starts)
+ (UIColor *)flatBar;
+ (UIColor *)flatCell;
+ (UIColor *)flatText;
+ (UIColor *)flatSub;
+ (UIColor *)flatSelected;
+ (UIColor *)flatField;
+ (UIColor *)flatChatBg;
+ (int)bubbleStyleSetting;
+ (UIImage *)flatBubbleOutgoing:(BOOL)out style:(int)st colorIndex:(int)ci;
+ (UIColor *)flatBlue;
+ (UIColor *)flatBackground;
+ (UIColor *)flatLine;
+ (void)applyFlatAppearance;             // appearance proxies for new bars/buttons (call at launch when the flat theme is on)
+ (void)styleNavBar:(UINavigationBar *)nb;
+ (void)styleTabBar:(UITabBar *)tb;
+ (void)styleTabItem:(UITabBarItem *)it icon:(int)w;      // flat tinted icons + grey/blue titles (iOS 7 theme)
+ (void)styleSegmented:(UISegmentedControl *)sg;         // flat blue outlined segments
+ (void)styleSearchBar:(UISearchBar *)sb;                 // flat grey field
+ (UIImage *)flatTinted:(UIImage *)mask color:(UIColor *)col;
+ (UIImage *)flatBubbleOutgoing:(BOOL)out;
+ (UIImage *)flatBarGlyph:(int)kind;
+ (UIImage *)flatIconMask:(int)w filled:(BOOL)f;
+ (UIBarButtonItem *)flatIconItem:(int)kind target:(id)t action:(SEL)a;   // 0 compose, 1 refresh (the system icons are white and would vanish on a white bar)
+ (void)darkOverscrollFor:(UITableView *)tv;      // dark area above the content, so pulling the list down does not reveal a pale gap
+ (void)applyThemeEverywhere;          // recolours every navigation bar (also the iPad split view panes) and tells open screens to redraw: "WAThemeChanged"
+ (NSArray *)navColorNames;
+ (UIColor *)linen;
+ (UIColor *)darkLinen;
+ (UIColor *)linenTile;                         // seamless tile cut from the supplied linen picture (Resources/bg_linen_tile.png); 1 image pixel = 1 screen pixel, so it stays sharp on every screen
+ (void)drawLinenInRect:(CGRect)r;               // tile + soft vignette, to call from drawRect
+ (UIView *)linenBackdropWithFrame:(CGRect)f;    // autoresizing view with that look, for the setup screens
+ (void)drawMetalBezelInRect:(CGRect)o width:(CGFloat)w radius:(CGFloat)rad;   // silver iOS 6 "ghiera": bright rim, brushed ring, dark inner edge, gloss on the upper half
+ (UIImage *)metalBezelImageSize:(CGFloat)d width:(CGFloat)w radius:(CGFloat)rad;   // the same ring as a transparent image (cached), for round badges
+ (UIImage *)bubbleOutgoing;
+ (NSArray *)bubbleColorNames;
+ (UIImage *)bubbleIndex:(int)i outgoing:(BOOL)out;
+ (int)bubbleStyle;                                  // 0 classic, 1 round, 2 iMessage
+ (void)setBubbleStyle:(int)s;
+ (BOOL)imessageAvailable;
+ (UIImage *)imessageWallpaper;
+ (UIImage *)bubbleStyle:(int)s colorIndex:(int)i outgoing:(BOOL)out;
+ (UIImage *)bubbleIndex:(int)i outgoing:(BOOL)out round:(BOOL)round;     // bubble image for a given colour preset (used by the picker preview)
+ (UIImage *)trashIcon:(CGFloat)size color:(UIColor *)color;    // drawn trash can (the emoji is not in the iOS 6 font)
+ (int)bubbleColorIndexOutgoing:(BOOL)out;
+ (void)setCurrentChat:(NSString *)cid;                  // the chat on screen: its own bubble colours (if any) override the global ones
+ (int)chatBubbleIndex:(NSString *)cid outgoing:(BOOL)out;   // -1 = default
+ (void)setChatBubbleIndex:(int)i outgoing:(BOOL)out forChat:(NSString *)cid;
+ (void)setBubbleColorIndex:(int)i outgoing:(BOOL)out;
+ (UIImage *)bubbleIncoming;
+ (CGFloat)tailWidth;                         // extra width a bubble image reserves for its tail
+ (UIImage *)sendButtonImage;                 // glossy blue pill with paper airplane
+ (UIImage *)micImageActive:(BOOL)active;     // microphone glyph (red while recording)
+ (UIView *)titleViewWithText:(NSString *)text; // navigation-bar header with the app icon
+ (UIImage *)avatarForName:(NSString *)name size:(CGFloat)size;
+ (UIImage *)tabIcon:(int)which;
+ (UIImage *)glyphMask:(int)which size:(CGFloat)pt;   // tab-bar picture as sharp vectors at any size (alpha mask); 10 = archive box, 11 = star
+ (UIImage *)scaled:(UIImage *)img max:(CGFloat)m;
+ (void)cardShadow:(UIView *)v;                       // iOS 7 light theme: a soft, modern drop shadow under a card (nothing in the dark theme or in iOS 6)
+ (NSString *)clock:(NSDate *)d;
+ (void)alert:(NSString *)msg;
+ (CGFloat)fs:(CGFloat)size;                  // font size, enlarged a little on iPad
+ (UIColor *)chatWallpaper;                   // plain colour behind the wallpaper image
+ (UIImage *)defaultChatWallpaper;
+ (void)addDefaultWallpaperTo:(UIView *)v;
+ (UIImage *)ticksForState:(WAMsgState)state; // clock / 1 grey tick / 2 grey ticks / 2 blue ticks
+ (UIImage *)greyButtonImage;                // light rounded-square face behind the microphone button
+ (UIImage *)inputBarBackground;             // metallic gradient of the chat input bar
+ (UIImage *)pillImage;                       // stretchable pill background for the input field
+ (UIImage *)attachButtonImage;
+ (UIImage *)stickerButtonImage;                                  // custom sticker button next to the send arrow               // round button with up arrow (left of the input pill)
+ (UIImage *)navIcon:(int)which;              // 0 voice call, 1 video call, 2 info (white, for the navigation bar)
+ (NSString *)listDate:(NSDate *)d;           // chat list: time / Yesterday / weekday / dd/MM/yyyy
+ (NSString *)lastSeen:(NSDate *)d;
+ (UIImage *)unsupportedIcon;
+ (UIImage *)playBadge;                       // round play triangle drawn over video thumbnails
+ (UIImage *)glossyButtonTop:(UIColor *)top bottom:(UIColor *)bottom border:(UIColor *)border;
+ (UIButton *)glossyButton:(NSString *)title top:(UIColor *)top bottom:(UIColor *)bottom border:(UIColor *)border frame:(CGRect)f;
+ (UIImage *)panelImage;
+ (UIImage *)mapPlaceholderSize:(CGSize)sz;           // "last seen today at 12:34"
// Draws a vertical gradient into the current graphics context (colours must be RGB).
+ (void)fillRect:(CGRect)r top:(UIColor *)t bottom:(UIColor *)b;
@end
void WACheckForUpdate(BOOL force);              // asks the project site if a newer WALegacy build (or a new WhatsApp web version) exists; alerts the user
void WASetRevision(int rev);                    // WhatsApp web revision announced by the site (fixes 405 without a new build)
BOOL WAFlatUIKit(void);                         // YES on iOS 7+ when UIKit would use the flat look
void WAInstallFlatTables(void);                 // iOS 7 theme: full-width white rows in grouped tables (call at launch, does nothing unless chosen)
void WAInstallClassicLook(void);                // forces the classic iOS 6 bars/colours on iOS 7+ (no-op elsewhere)
extern BOOL gWARecording;                                   // a voice note is being recorded: no incoming-message sounds
@interface WAUI (Emoji)
+ (NSString *)emojiFix:(NSString *)s;     // emoji newer than iOS 6 -> the nearest one iOS 6 can draw (no more empty squares)
@end
