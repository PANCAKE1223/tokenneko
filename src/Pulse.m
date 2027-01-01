#import <Cocoa/Cocoa.h>
#import <WebKit/WebKit.h>
#import "PetView.h"
static NSString *base;
static BOOL englishUI(void){
 NSString *choice=[NSUserDefaults.standardUserDefaults stringForKey:@"uiLanguage"];
 return choice?[choice isEqual:@"en"]:![NSLocale.preferredLanguages.firstObject hasPrefix:@"zh"];
}
static NSString *pageURL(BOOL pet){
 NSString *root=englishUI()?[base stringByAppendingString:@"en/"]:base;
 if(!pet)return root;
 return [root stringByAppendingString:[NSUserDefaults.standardUserDefaults boolForKey:@"showWeekly"]?@"pet#weekly":@"pet"];
}
@interface Speech:NSView
@property(copy) NSString *line;
@property BOOL above,right;
@end
@implementation Speech
-(void)drawRect:(NSRect)dirty{
 // Three-point pixels. Reflect the outline and tail together, keeping text upright.
 CGFloat w=self.bounds.size.width,h=self.bounds.size.height;
 NSColor *ink=[NSColor colorWithSRGBRed:.12 green:.09 blue:.21 alpha:1];
 NSColor *paper=[NSColor colorWithSRGBRed:.97 green:.95 blue:1 alpha:1];
 void (^pixel)(CGFloat,CGFloat,CGFloat,CGFloat,NSColor*)=^(CGFloat x,CGFloat y,CGFloat a,CGFloat b,NSColor *color){
  [color setFill];
  NSRectFill(NSMakeRect(self.right?x:w-x-a,self.above?y:h-y-b,a,b));
 };
 pixel(6,12,w-12,42,ink);pixel(3,15,w-6,36,ink);pixel(0,18,w,30,ink);
 pixel(12,0,6,15,ink);pixel(18,3,6,12,ink);pixel(24,6,6,9,ink);pixel(30,9,6,6,ink);
 pixel(6,15,w-12,36,paper);pixel(3,18,w-6,30,paper);
 pixel(6,15,w-12,3,[NSColor colorWithSRGBRed:.79 green:.69 blue:.98 alpha:1]);
 for(int i=0;i<4;i++)pixel(15+3*i,3+3*i,3,15-3*i,paper);
 NSMutableAttributedString *s=[[[NSMutableAttributedString alloc]initWithString:self.line attributes:@{NSFontAttributeName:[NSFont monospacedDigitSystemFontOfSize:15 weight:NSFontWeightBold],NSForegroundColorAttributeName:ink}] autorelease];
 NSRange number=[self.line rangeOfString:@"[0-9]+([.][0-9]+)?%" options:NSRegularExpressionSearch];
 if(number.location!=NSNotFound)[s addAttribute:NSForegroundColorAttributeName value:[NSColor colorWithSRGBRed:.39 green:.18 blue:.78 alpha:1] range:number];
 [s drawAtPoint:NSMakePoint(round((w-s.size.width)/2),round((self.above?34:22)-s.size.height/2))];
}
@end
static NSRect speechFrame(NSRect pet,NSRect screen,Speech *view){
 NSRect safe=NSInsetRect(screen,6,6);
 CGFloat w=view.frame.size.width,h=view.frame.size.height;
 view.right=NSMidX(pet)<=NSMidX(safe);
 view.above=NSMidY(pet)<=NSMidY(safe);
 CGFloat x=view.right?NSMidX(pet)+pet.size.width*.2-15:NSMidX(pet)-pet.size.width*.2-w+15;
 CGFloat y=view.above?NSMaxY(pet)+1:NSMinY(pet)-h-1;
 return NSMakeRect(round(MAX(NSMinX(safe),MIN(x,NSMaxX(safe)-w))),round(MAX(NSMinY(safe),MIN(y,NSMaxY(safe)-h))),w,h);
}
static NSString *quotaLine(NSDictionary *data){
 NSDictionary *limits=data[@"limits"];
 for(NSString *key in @[@"primary",@"secondary"]){
  NSDictionary *q=limits[key];
  if(![q isKindOfClass:NSDictionary.class]||[q[@"window_minutes"] intValue]!=300)continue;
  NSNumber *used=q[@"used_percent"];
  if(![used isKindOfClass:NSNumber.class]||[q[@"resets_at"] doubleValue]<=NSDate.date.timeIntervalSince1970)break;
  return [NSString stringWithFormat:(englishUI()?@"5-hour quota: %g%% left, meow!":@"五小时剩余额度 %g%% 喵。"),MAX(0.,MIN(100.,100.-used.doubleValue))];
 }
 return (englishUI()?@"Waiting for a quota update, meow!":@"五小时额度待更新喵。");
}

@interface Drag:NSView<WKScriptMessageHandler>
@property(nonatomic,assign) WKWebView *web;
@property(nonatomic,assign) PetView *cat;
@property NSInteger current,speechID;
@property double quotaReset, quotaBaseline;
@property BOOL polling;
@property(retain) NSPanel *bubble;
@property NSRect chart;
@property BOOL sleeping;
@property CGFloat expandedWidth, petSide, wheel;
@property NSPoint offset, downPoint, downOrigin;
@property BOOL draggingPet, movedPet;
-(void)togglePet;
@end
@interface Corner:NSView
@property BOOL left,top;
@property NSRect start;
@property NSPoint point;
@property(assign) Drag *grip;
@end
static void layoutPanel(Drag *grip, CGFloat w, BOOL left, BOOL top, NSRect start){
 NSPanel *panel=(NSPanel*)grip.window;
 NSRect screen=(panel.screen ?: NSScreen.mainScreen).visibleFrame;
 CGFloat x=left?NSMaxX(start):NSMinX(start), y=top?NSMinY(start):NSMaxY(start);
 CGFloat maxW=left?x-NSMinX(screen):NSMaxX(screen)-x;
 CGFloat maxH=top?NSMaxY(screen)-y:y-NSMinY(screen);
 w=MAX(220,MIN(round(w),floor(MIN(maxW,maxH*360/314))));
 BOOL mini=w<=220;
 CGFloat h=mini?28:round(w*314/360);
 [panel setFrame:NSMakeRect(left?x-w:x,top?y:y-h,w,h) display:NO];
 grip.web.frame=NSMakeRect(0,0,w,h);
 grip.frame=mini?NSMakeRect(0,0,w,h):NSMakeRect(82*w/360,h-49*w/360,147*w/360,49*w/360);
 for(NSView *v in panel.contentView.subviews)if([v isKindOfClass:Corner.class]){
  Corner *c=(Corner*)v;
  CGFloat side=mini?14:19;
  c.frame=NSMakeRect(c.left?0:w-side,c.top?h-side:0,side,side);
 }
 [panel invalidateCursorRectsForView:panel.contentView];
 [panel invalidateShadow];
}
@implementation Corner
-(BOOL)acceptsFirstMouse:(NSEvent*)event{return YES;}
-(void)resetCursorRects{
 NSImage *img=[[NSImage alloc]initWithSize:NSMakeSize(24,24)];
 [img lockFocus];
 NSString *arrow=self.left==self.top?@"↖︎":@"↗︎";
 [arrow drawAtPoint:NSMakePoint(1,0) withAttributes:@{NSFontAttributeName:[NSFont boldSystemFontOfSize:21],NSForegroundColorAttributeName:NSColor.blackColor,NSStrokeColorAttributeName:NSColor.whiteColor,NSStrokeWidthAttributeName:@(-5)}];
 [img unlockFocus];
 [self addCursorRect:self.bounds cursor:[[NSCursor alloc]initWithImage:img hotSpot:NSMakePoint(12,12)]];
}
-(void)mouseDown:(NSEvent*)e{
 self.start=self.window.frame;
 self.point=NSEvent.mouseLocation;
}
-(void)mouseDragged:(NSEvent*)e{
 NSPoint now=NSEvent.mouseLocation;
 CGFloat dx=(now.x-self.point.x)*(self.left?-1:1),dy=(now.y-self.point.y)*(self.top?1:-1);
 CGFloat delta=fabs(dx)>=fabs(dy)?dx:dy*360/314;
 layoutPanel(self.grip,self.start.size.width+delta,self.left,self.top,self.start);
}
-(void)mouseUp:(NSEvent*)e{if(self.window.frame.size.width>220)[NSUserDefaults.standardUserDefaults setDouble:self.window.frame.size.width forKey:@"expandedWidth"];}
@end

@implementation Drag
-(void)dismissSpeech{
 self.speechID++;
 [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(dismissSpeech) object:nil];
 [self.bubble orderOut:nil];
}
-(void)say:(NSString*)line{
 if(!self.bubble){
  NSPanel *b=[[NSPanel alloc]initWithContentRect:NSMakeRect(0,0,222,54) styleMask:NSWindowStyleMaskBorderless|NSWindowStyleMaskNonactivatingPanel backing:NSBackingStoreBuffered defer:NO];
  b.opaque=NO;b.backgroundColor=NSColor.clearColor;b.hasShadow=NO;b.ignoresMouseEvents=YES;
  b.level=self.window.level+1;b.hidesOnDeactivate=NO;b.collectionBehavior=self.window.collectionBehavior;
  b.contentView=[[[Speech alloc]initWithFrame:b.contentView.bounds] autorelease];
  self.bubble=b;[b release];
 }
 Speech *view=(Speech*)self.bubble.contentView;
 view.line=line;
 CGFloat width=MAX(222,ceil([line sizeWithAttributes:@{NSFontAttributeName:[NSFont monospacedDigitSystemFontOfSize:15 weight:NSFontWeightBold]}].width)+36);
 [view setFrameSize:NSMakeSize(width,54)];
 [self.bubble setFrame:speechFrame(self.window.frame,(self.window.screen ?: NSScreen.mainScreen).visibleFrame,view) display:NO];
 [view setNeedsDisplay:YES];[self.bubble orderFrontRegardless];
}
-(void)checkUsage:(NSDictionary*)data{
 if(![data[@"limits"] isKindOfClass:NSDictionary.class])return;
 for(NSString *key in @[@"primary",@"secondary"]){
  NSDictionary *q=data[@"limits"][key];
  if(![q isKindOfClass:NSDictionary.class]||![q[@"window_minutes"] isEqual:@300]||
    ![q[@"used_percent"] isKindOfClass:NSNumber.class]||![q[@"resets_at"] isKindOfClass:NSNumber.class])continue;
  double reset=[q[@"resets_at"] doubleValue],used=[q[@"used_percent"] doubleValue];
  if(reset<=NSDate.date.timeIntervalSince1970||used<0||used>100)return;
  NSUserDefaults *prefs=NSUserDefaults.standardUserDefaults;
  NSInteger step=5*(NSInteger)floor((used+1e-7)/5);
  if(!self.quotaReset){
   NSDictionary *saved=[prefs dictionaryForKey:@"quotaCheckpoint"];
   self.quotaReset=[saved[@"reset"] doubleValue];
   self.quotaBaseline=[saved[@"step"] integerValue];
  }
  BOOL first=!self.quotaReset;
  BOOL fresh=self.quotaReset<=NSDate.date.timeIntervalSince1970||fabs(reset-self.quotaReset)>60;
  if(!fresh && step<=self.quotaBaseline)return;
  NSInteger spent=first?0:step-(fresh?0:self.quotaBaseline);
  self.quotaReset=reset;
  self.quotaBaseline=step;
  [prefs setObject:@{@"reset":@(reset),@"step":@(step)} forKey:@"quotaCheckpoint"];
  if(spent<5)return;
  [self dismissSpeech];
  [self say:[NSString stringWithFormat:(englishUI()?@"%ld%% flew away! %g%% left, meow!":@"%ld%%的token飞走了！还剩%g%%喵"),(long)spent,100-used]];
  [self performSelector:@selector(dismissSpeech) withObject:nil afterDelay:3];
  return;
 }
}
-(void)pollUsage:(NSTimer*)timer{
 if(self.polling)return;
 self.polling=YES;
 NSURLRequest *req=[NSURLRequest requestWithURL:[NSURL URLWithString:[base stringByAppendingString:@"quota"]] cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:10];
 [[NSURLSession.sharedSession dataTaskWithRequest:req completionHandler:^(NSData *data,NSURLResponse *response,NSError *error){
  id json=data?[NSJSONSerialization JSONObjectWithData:data options:0 error:nil]:nil;
  dispatch_async(dispatch_get_main_queue(),^{
   self.polling=NO;
   if([json isKindOfClass:NSDictionary.class])[self checkUsage:json];
  });
 }] resume];
}
-(void)rightMouseDown:(NSEvent*)event{
 if(!self.sleeping)return;
 [self dismissSpeech];
 NSInteger token=self.speechID;
 NSURL *url=[NSURL URLWithString:[base stringByAppendingString:@"quota"]];
 NSMutableURLRequest *req=[NSMutableURLRequest requestWithURL:url];
 req.timeoutInterval=6;
 [[NSURLSession.sharedSession dataTaskWithRequest:req completionHandler:^(NSData *data,NSURLResponse *response,NSError *error){
  id result=data?[NSJSONSerialization JSONObjectWithData:data options:0 error:nil]:nil;
  NSString *line=[result isKindOfClass:NSDictionary.class]?quotaLine(result):(englishUI()?@"Quota unavailable, meow!":@"暂时读不到额度喵。");
  dispatch_async(dispatch_get_main_queue(),^{
   if(token!=self.speechID||!self.sleeping)return;
   [self say:line];
   [self performSelector:@selector(dismissSpeech) withObject:nil afterDelay:3];
  });
 }] resume];
}

-(BOOL)acceptsFirstMouse:(NSEvent*)event{return YES;}
-(void)togglePet{
 [self dismissSpeech];
 NSWindow *panel=self.window;
 NSRect f=panel.frame,r=(panel.screen ?: NSScreen.mainScreen).visibleFrame;
 self.sleeping=!self.sleeping;
 self.chart=NSZeroRect;
 self.current=-1;
 if(self.sleeping){
  self.expandedWidth=MAX(221,f.size.width);
  if(f.size.width<=220)self.expandedWidth=360;
  [NSUserDefaults.standardUserDefaults setDouble:self.expandedWidth forKey:@"expandedWidth"];
 }
 CGFloat w=self.sleeping?self.petSide:MIN(self.expandedWidth,MIN(r.size.width,r.size.height*360/314));
 CGFloat h=self.sleeping?self.petSide:round(w*314/360);
 CGFloat x=MAX(NSMinX(r),MIN(NSMaxX(r)-w,NSMidX(f)-w/2));
 CGFloat y=MAX(NSMinY(r),MIN(NSMaxY(r)-h,NSMinY(f)));
 if(!self.sleeping)self.offset=NSMakePoint(f.origin.x-x,f.origin.y-y);
 else {
  x=MAX(NSMinX(r),MIN(NSMaxX(r)-w,f.origin.x+self.offset.x));
  y=MAX(NSMinY(r),MIN(NSMaxY(r)-h,f.origin.y+self.offset.y));
 }
 NSRect next=NSMakeRect(x,y,w,h);
 for(NSView *v in panel.contentView.subviews)if([v isKindOfClass:Corner.class])v.hidden=self.sleeping;
 if(self.sleeping){
  [panel setFrame:next display:NO];
  self.frame=NSMakeRect(0,0,w,h);
  [self.web.configuration.userContentController removeScriptMessageHandlerForName:@"pulse"];
  [self.web stopLoading];[self.web removeFromSuperview];self.web=nil;
  [self.cat displaySide:w];
 }else{
  [self.cat pausePet];
  WKWebViewConfiguration *cfg=[[[WKWebViewConfiguration alloc]init] autorelease];
  cfg.websiteDataStore=[WKWebsiteDataStore nonPersistentDataStore];
  [cfg.userContentController addScriptMessageHandler:self name:@"pulse"];
  WKWebView *web=[[[WKWebView alloc]initWithFrame:NSMakeRect(0,0,w,h) configuration:cfg] autorelease];
  [web setValue:@NO forKey:@"drawsBackground"];
  [panel.contentView addSubview:web positioned:NSWindowBelow relativeTo:self];
  self.web=web;
  layoutPanel(self,w,NO,YES,next);
  [web addTrackingArea:[[[NSTrackingArea alloc] initWithRect:NSZeroRect options:NSTrackingActiveAlways|NSTrackingMouseMoved|NSTrackingMouseEnteredAndExited|NSTrackingInVisibleRect owner:self userInfo:nil] autorelease]];
  [web loadRequest:[NSURLRequest requestWithURL:[NSURL URLWithString:pageURL(YES)]]];
 }
 [panel invalidateShadow];
}
-(void)scrollWheel:(NSEvent*)e{
 if(!self.sleeping||self.draggingPet||e.momentumPhase!=NSEventPhaseNone)return;
 CGFloat delta=e.scrollingDeltaY;
 if(!delta || fabs(delta)<fabs(e.scrollingDeltaX))return;
 if(e.isDirectionInvertedFromDevice)delta=-delta;
 if(e.phase==NSEventPhaseBegan||delta*self.wheel<0)self.wheel=0;
 self.wheel+=e.hasPreciseScrollingDeltas?delta/24.0:copysign(1,delta);
 NSInteger steps=trunc(self.wheel);
 if(!steps)return;
 self.wheel-=steps;
 CGFloat side=MAX(40,MIN(124,self.petSide+steps*12));
 if(side==self.petSide)return;
 NSWindow *panel=self.window;
 NSRect old=panel.frame,screen=(panel.screen ?: NSScreen.mainScreen).visibleFrame;
 NSPoint a=e.locationInWindow;
 CGFloat x=old.origin.x+a.x*(1-side/old.size.width);
 CGFloat y=old.origin.y+a.y*(1-side/old.size.height);
 x=MAX(NSMinX(screen),MIN(NSMaxX(screen)-side,round(x)));
 y=MAX(NSMinY(screen),MIN(NSMaxY(screen)-side,round(y)));
 [self dismissSpeech];
 self.petSide=side;
 [panel setFrame:NSMakeRect(x,y,side,side) display:NO];
 self.frame=NSMakeRect(0,0,side,side);
 [self.cat displaySide:side];
 [panel invalidateShadow];
 [NSUserDefaults.standardUserDefaults setDouble:side forKey:@"petSide"];
}
-(void)trackPoint:(NSPoint)point {
 NSRect r=self.chart;
 NSInteger index=NSPointInRect(point,r)?MIN(6,(NSInteger)((point.x-r.origin.x)*7/r.size.width)):-1;
 if(index==self.current)return;
 self.current=index;
 [self.web evaluateJavaScript:[NSString stringWithFormat:@"window.pulseHover?.(%ld)",(long)index] completionHandler:nil];
}
-(void)mouseEntered:(NSEvent*)event{[self mouseMoved:event];}
-(void)mouseMoved:(NSEvent*)event{[self trackPoint:[self.web convertPoint:event.locationInWindow fromView:nil]];}
-(void)mouseExited:(NSEvent*)event{[self trackPoint:NSMakePoint(-1,-1)];}
-(void)mouseDown:(NSEvent*)e{if(e.clickCount==2){
 if(self.sleeping){[self togglePet];return;}
 NSRect f=self.window.frame,r=self.window.screen.visibleFrame;
 layoutPanel(self,360,NSMidX(f)>NSMidX(r),NSMidY(f)<NSMidY(r),f);
 }else if(self.sleeping){
 self.downPoint=NSEvent.mouseLocation;
 self.downOrigin=self.window.frame.origin;
 self.movedPet=NO;self.draggingPet=YES;
 }else [self.window performWindowDragWithEvent:e];}
-(void)mouseUp:(NSEvent*)e{
 if(self.draggingPet && self.movedPet)
  [self.cat drop];
 if(self.sleeping && self.draggingPet && !self.movedPet && e.clickCount==1)
  [self.cat tap];
 self.draggingPet=NO;
}
-(void)mouseDragged:(NSEvent*)e{
 if(!self.sleeping||!self.draggingPet)return;
 NSPoint now=NSEvent.mouseLocation;
 if(!self.movedPet && hypot(now.x-self.downPoint.x,now.y-self.downPoint.y)<4)return;
 if(!self.movedPet){
  [self dismissSpeech];
  [self.cat swing:now.x>=self.downPoint.x?1:-1];
 }
 self.movedPet=YES;
 [self.window setFrameOrigin:NSMakePoint(self.downOrigin.x+now.x-self.downPoint.x,self.downOrigin.y+now.y-self.downPoint.y)];
}
-(void)resetCursorRects{[self addCursorRect:self.bounds cursor:NSCursor.openHandCursor];}
-(void)userContentController:(WKUserContentController*)c didReceiveScriptMessage:(WKScriptMessage*)m{
 if(self.sleeping||m.webView!=self.web)return;
 if([m.body isKindOfClass:NSArray.class] && [m.body count]==4){
 NSArray *a=m.body;
 self.chart=NSMakeRect([a[0] doubleValue],[a[1] doubleValue],[a[2] doubleValue],[a[3] doubleValue]);
 self.current=-2;
 [self trackPoint:[self.web convertPoint:self.window.mouseLocationOutsideOfEventStream fromView:nil]];
 return;
 }
 if([m.body isEqual:@"primary"]||[m.body isEqual:@"secondary"]){
  [NSUserDefaults.standardUserDefaults setBool:[m.body isEqual:@"secondary"] forKey:@"showWeekly"];
  return;
 }
 if([m.body isEqual:@"language"]){
  [NSUserDefaults.standardUserDefaults setObject:englishUI()?@"zh":@"en" forKey:@"uiLanguage"];
  [self.web loadRequest:[NSURLRequest requestWithURL:[NSURL URLWithString:pageURL(YES)]]];
  return;
 }
 if([m.body isEqual:@"close"])[NSApp terminate:nil];
 else if([m.body isEqual:@"pet"]&&!self.sleeping)[self togglePet];
 else if([m.body isEqual:@"more"])[NSWorkspace.sharedWorkspace openURL:[NSURL URLWithString:pageURL(NO)]];
}
@end
int main(){@autoreleasepool{
 [NSApplication sharedApplication];
 NSTask *task=[NSTask new];
 task.launchPath=[NSBundle.mainBundle.executablePath.stringByDeletingLastPathComponent stringByAppendingPathComponent:@"PulseService"];
 task.arguments=@[@"--child",[NSString stringWithFormat:@"%d",NSProcessInfo.processInfo.processIdentifier]];
 NSPipe *input=[NSPipe pipe],*output=[NSPipe pipe];
 task.standardInput=input; task.standardOutput=output;
 NSError *err=nil;
 if([task launchAndReturnError:&err]){
 NSData *line=output.fileHandleForReading.availableData;
 base=[[[NSString alloc]initWithData:line encoding:NSUTF8StringEncoding] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
 }
 if(![base hasPrefix:@"http://127.0.0.1:"]){
 NSAlert *alert=[NSAlert new];alert.messageText=(englishUI()?@"Could not start tokenneko":@"tokenneko 启动失败");alert.informativeText=err.localizedDescription ?: (englishUI()?@"The local service did not start. Check the app bundle.":@"本地服务未启动，请检查安装包。");[alert runModal];return 1;
 }
 [NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
 NSRect r=NSScreen.mainScreen.visibleFrame;
 NSPanel *p=[[NSPanel alloc]initWithContentRect:NSMakeRect(NSMaxX(r)-380,NSMinY(r)+30,360,314) styleMask:NSWindowStyleMaskNonactivatingPanel|NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
 p.acceptsMouseMovedEvents=YES;p.opaque=NO;p.backgroundColor=NSColor.clearColor;p.level=NSFloatingWindowLevel;p.hasShadow=YES;p.hidesOnDeactivate=NO;
 p.collectionBehavior=NSWindowCollectionBehaviorCanJoinAllSpaces|NSWindowCollectionBehaviorFullScreenAuxiliary;

 Drag *drag=[[Drag alloc]initWithFrame:NSMakeRect(0,265,214,49)];
 PetView *cat=[PetView new];
 [p.contentView addSubview:cat];[p.contentView addSubview:drag];
 drag.cat=cat;
 for(int i=0;i<4;i++){
  Corner *c=[Corner new];c.grip=drag;c.left=(i&1)!=0;c.top=(i&2)!=0;
  [p.contentView addSubview:c];
 }
 CGFloat saved=[NSUserDefaults.standardUserDefaults doubleForKey:@"expandedWidth"];
 CGFloat side=[NSUserDefaults.standardUserDefaults doubleForKey:@"petSide"];
 drag.petSide=side>=40 && side<=124?side:124;
 [drag togglePet];
 if(saved>220)drag.expandedWidth=saved;
 [p setFrameOrigin:NSMakePoint(NSMaxX(r)-drag.petSide-24,NSMinY(r)+30)];
 [drag pollUsage:nil];
 [NSTimer scheduledTimerWithTimeInterval:15 target:drag selector:@selector(pollUsage:) userInfo:nil repeats:YES];
 [p orderFrontRegardless];[NSApp run];
}return 0;}
