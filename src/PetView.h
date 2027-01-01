#import <QuartzCore/QuartzCore.h>

// Each sprite is a transparent canvas in the original pixel grid.
static CALayer *part(CALayer *parent, NSString *name, CGFloat x, CGFloat y){
 CALayer *layer=[CALayer layer];
 layer.bounds=parent.bounds;
 layer.anchorPoint=CGPointMake(x,1-y);
 layer.position=CGPointMake(x*parent.bounds.size.width,(1-y)*parent.bounds.size.height);
 if(name){
  NSImage *image=[[[NSImage alloc] initWithContentsOfFile:[NSBundle.mainBundle pathForResource:name ofType:@"svg"]] autorelease];
  layer.contents=(id)[image CGImageForProposedRect:NULL context:nil hints:nil];
  layer.magnificationFilter=kCAFilterNearest;
  layer.minificationFilter=kCAFilterNearest;
 }
 [parent addSublayer:layer];
 return layer;
}
static CAKeyframeAnimation *motion(CALayer *layer,NSString *key,NSArray *values,double duration,BOOL loop){
 CAKeyframeAnimation *a=[CAKeyframeAnimation animationWithKeyPath:key];
 a.values=values;a.duration=duration;a.repeatCount=loop?HUGE_VALF:0;
 a.calculationMode=kCAAnimationCubic;
 [layer addAnimation:a forKey:key];
 return a;
}
@interface PetView:NSView{
 CALayer *pose,*eyes,*ear,*dot,*wink;
 BOOL tiny;
}
-(void)displaySide:(CGFloat)side;
-(void)pausePet;
-(void)tap;
-(void)swing:(int)direction;
-(void)drop;
@end
@implementation PetView
-(NSView*)hitTest:(NSPoint)p{return nil;}
-(BOOL)reduced{return NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion;}
-(void)blink{
 if(!self.reduced)motion(eyes,@"transform.scale.y",@[@1,@.32,@.32,@1],.18,NO);
 [self performSelector:@selector(blink) withObject:nil afterDelay:2.5+arc4random_uniform(3150)/1000.];
}
-(void)perk{
 if(!self.reduced){
  if(tiny)motion(ear,@"transform.scale.y",@[@1,@1.29,@.96,@1.10,@1],.4,NO);
  else motion(ear,@"transform.rotation.z",@[@0,@(-.29),@.10,@(-.20),@.05,@0],.39,NO);
 }
 [self performSelector:@selector(perk) withObject:nil afterDelay:4+arc4random_uniform(5400)/1000.];
}
-(void)pausePet{
 [NSObject cancelPreviousPerformRequestsWithTarget:self];
 self.hidden=YES;
 self.layer.sublayers=nil;
 pose=eyes=ear=dot=wink=nil;
}
-(void)displaySide:(CGFloat)side{
 [CATransaction begin];[CATransaction setDisableActions:YES];
 [self pausePet];
 self.hidden=NO;
 self.frame=NSMakeRect(0,0,side,side);
 self.wantsLayer=YES;
 tiny=side<=40;
 pose=part(self.layer,nil,.5,.48);
 if(tiny){
  part(pose,@"cat",.5,.5);
  ear=part(pose,@"catEar",.78,.4);
  eyes=part(pose,nil,.5,.575);
  part(eyes,@"leftEye",.5,.5);
  dot=part(eyes,@"rightEye",.5,.5);
  wink=part(pose,@"wink",.5,.5);wink.opacity=0;
 }else{
  CALayer *torso=part(pose,nil,.5,.72);
  ear=part(torso,@"ear",.72,.30);
  part(torso,@"body",.5,.5);
  eyes=part(torso,@"eyes",.5,.47);
  part(pose,@"feet",.5,.5);
  if(!self.reduced)motion(torso,@"transform.scale.y",@[@1,@1.0525,@1],3.6,YES);
 }
 [CATransaction commit];
 if(!self.reduced){
  [self performSelector:@selector(blink) withObject:nil afterDelay:2.5+arc4random_uniform(3000)/1000.];
  [self performSelector:@selector(perk) withObject:nil afterDelay:4+arc4random_uniform(4800)/1000.];
 }
}
-(void)tap{
 [pose removeAllAnimations];
 if(self.reduced){motion(pose,@"opacity",@[@1,@.7,@1],.16,NO);return;}
 if(tiny){
  [NSObject cancelPreviousPerformRequestsWithTarget:self];
  [eyes removeAllAnimations];[ear removeAllAnimations];
  motion(dot,@"opacity",@[@1,@0,@0,@1],.22,NO);
  motion(wink,@"opacity",@[@0,@1,@1,@0],.22,NO);
  CAKeyframeAnimation *a=[CAKeyframeAnimation animationWithKeyPath:@"transform.rotation.z"];
  a.values=@[@0,@.17,@(-.15),@.08,@(-.05),@0];a.duration=.55;
  a.beginTime=CACurrentMediaTime()+.22;a.calculationMode=kCAAnimationCubic;
  [pose addAnimation:a forKey:@"transform.rotation.z"];
  [self performSelector:@selector(blink) withObject:nil afterDelay:3.4];
  [self performSelector:@selector(perk) withObject:nil afterDelay:5.1];
 }else{
  motion(pose,@"transform.rotation.z",@[@0,@.05,@.27,@(-.24),@.15,@(-.10),@.05,@(-.02),@0],.82,NO);
  motion(pose,@"transform.scale",@[@1,@.93,@.89,@.9,@.95,@.98,@1],.75,NO);
 }
}
-(void)swing:(int)d{
 if(self.reduced)return;
 [pose removeAllAnimations];
 double v=d*(tiny?.19:.157);
 motion(pose,@"transform.rotation.z",@[@0,@(v),@0,@(-v),@0],.72,YES);
 motion(pose,@"transform.translation.x",@[@0,@(-v*self.frame.size.width*.22),@0,@(v*self.frame.size.width*.22),@0],.72,YES);
 motion(pose,@"transform.scale",@[@1,@.91,@1,@.91,@1],.72,YES);
}
-(void)drop{
 double v=[[pose.presentationLayer valueForKeyPath:@"transform.rotation.z"] doubleValue];
 [pose removeAllAnimations];
 if(!self.reduced)motion(pose,@"transform.rotation.z",@[@(v),@(-v*.22),@0],.23,NO);
}
@end
