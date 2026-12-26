// Copyright (c) 2026 AndyOldTech (andygeeked). All Rights Reserved.
#import <UIKit/UIKit.h>
#import "WAModels.h"

// iPad: narrow column of icons on the left (replaces the tab bar), in the classic iOS 6 chrome style.
@interface WASideRail : UIView
@property (nonatomic, copy) void (^onSelect)(NSInteger tab);     // tab = index in the tab bar controller
@property (nonatomic, assign) NSInteger selected;
- (void)setUnread:(NSInteger)n;
@end

@interface WASplitContainer : UIViewController
@property (nonatomic, strong) UIViewController *master, *detail;
@property (nonatomic, strong) WASideRail *rail;                // optional: icon column left of the chat list
@property (nonatomic, strong, readonly) UIViewController *info; // optional: contact-info column on the right
@property (nonatomic, assign) BOOL full;
- (id)initWithMaster:(UIViewController *)m detail:(UIViewController *)d;
- (void)setFull:(BOOL)f animated:(BOOL)anim;
- (void)showInfo:(UIViewController *)c animated:(BOOL)anim;
- (void)hideInfoAnimated:(BOOL)anim;
@end

@interface AppDelegate : UIResponder <UIApplicationDelegate, UISplitViewControllerDelegate>
@property (strong, nonatomic) UIWindow *window;
@property (strong, nonatomic) UITabBarController *tabs;
@property (strong, nonatomic) UINavigationController *detailNav;
@property (strong, nonatomic) UIViewController *split;     // iPad only: WASplitContainer (list + chat)
@property (nonatomic, assign) BOOL fullChat;               // iPad: chat shown full screen (chat list hidden)
@property (strong, nonatomic) WAChat *infoChat;            // iPad: chat whose info is shown in the right column
@property (strong, nonatomic) WAChat *openedChat;          // iPad: chat open in the detail pane
@property (strong, nonatomic) WAChat *heldChat;            // iPad: chat that was open while another rail section (Status, Calls...) is shown
- (void)toggleFullScreenChat;
- (void)showInfoForChat:(WAChat *)chat writeShortcut:(BOOL)ws;   // iPad: contact info in the right column
- (void)toggleInfoForChat:(WAChat *)chat;
- (void)hideInfoPanel;
- (void)openChat:(WAChat *)chat;
- (void)showEmptyDetail;   // iPad: blank detail pane (e.g. after the open chat was deleted)
- (void)pushChat:(WAChat *)chat;
@end
