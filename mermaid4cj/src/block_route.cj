// Edge endpoints, bend selection, loops and marker trimming from the renderer block/render.ts.
package mermaid4cj
import std.collection.ArrayList
import std.math.{abs,sqrt,sin,cos,asin,atan2}

internal func blockTrim(marker:String):Float64 {return match(marker){case "arrow_point"=>7.0;case "arrow_circle"=>8.0;case "arrow_cross"=>4.0;case _=>0.0}}
internal func blockMarker(marker:String,x:Float64,y:Float64,dx:Float64,dy:Float64,color:String):String {
    let cx=x-dx*4.0;let cy=y-dy*4.0
    if(marker=="arrow_point"){let bx=x-dx*8.0;let by=y-dy*8.0
        return "<path class=\"mermaid4cj-marker\" d=\"M"+archPt(x,y)+"L"+archPt(bx-dy*3.36,by+dx*3.36)+"L"+archPt(bx+dy*3.36,by-dx*3.36)+"Z\" fill=\""+color+"\" stroke=\"none\"/>"}
    if(marker=="arrow_circle"){return "<circle class=\"mermaid4cj-marker\" cx=\""+chartNum(cx)+"\" cy=\""+chartNum(cy)+"\" r=\"3.5\" fill=\""+color+"\" stroke=\"none\"/>"}
    if(marker=="arrow_cross"){let ux=(dx-dy)*3.5;let uy=(dy+dx)*3.5;let vx=(dx+dy)*3.5;let vy=(dy-dx)*3.5
        return "<path class=\"mermaid4cj-marker\" d=\"M"+archPt(cx-ux,cy-uy)+"L"+archPt(cx+ux,cy+uy)+"M"+archPt(cx-vx,cy-vy)+"L"+archPt(cx+vx,cy+vy)+"\"/>"}
    return ""
}
private func blockRound(v:BlockView):Bool{return v.shape=="circle" || v.shape=="dbl-circ"}
private func blockHitY(v:BlockView,x:Float64,sign:Float64):Float64 {
    let hw=v.bw/2.0;let hh=v.bh/2.0;let d=abs(x-v.x)
    let reach=if(blockRound(v)){sqrt(max(hw*hw-d*d,0.0))}else if(v.shape=="diam"){hh*max(1.0-d/hw,0.0)}
        else if(v.shape=="block_arrow" && (v.item.mask & 12)==0 && v.item.mask!=0){hh-7.0}else{hh}
    return v.y+sign*reach
}
private func blockHitX(v:BlockView,y:Float64,sign:Float64):Float64 {
    let hw=v.bw/2.0;let hh=v.bh/2.0;let d=abs(y-v.y)
    let reach=if(blockRound(v)){sqrt(max(hh*hh-d*d,0.0))}else if(v.shape=="diam"){hw*max(1.0-d/hh,0.0)}
        else if(v.shape=="odd" && sign<0.0){hw-v.bh/4.0}else if(v.shape.startsWith("lean-") || v.shape.startsWith("trap-")){hw-v.bh/8.0}
        else if(v.shape=="block_arrow" && (v.item.mask & 3)==0 && v.item.mask!=0){hw-7.0}else{hw}
    return v.x+sign*reach
}
private func blockBorder(v:BlockView,x:Float64,y:Float64):(Float64,Float64){
    let dx=x-v.x;let dy=y-v.y;let hw=v.bw/2.0;let hh=v.bh/2.0
    let k=if(dx==0.0 && dy==0.0){0.0}else if(blockRound(v)){hw/sqrt(dx*dx+dy*dy)}
        else if(v.shape=="diam"){1.0/(abs(dx)/hw+abs(dy)/hh)}else {min(if(dx==0.0){Float64.Max}else{hw/abs(dx)},if(dy==0.0){Float64.Max}else{hh/abs(dy)})}
    return(v.x+dx*k,v.y+dy*k)
}
private func blockHits(p:Array<Float64>,s:BlockView,t:BlockView,others:ArrayList<BlockView>):Int64 {
    var count:Int64=0;for(o in others where o.index!=s.index && o.index!=t.index){for(i in 2..p.size:2){
        if(c4HitRect(o.x-o.bw/2.0+1.0,o.y-o.bh/2.0+1.0,o.x+o.bw/2.0-1.0,o.y+o.bh/2.0-1.0,p[i-2],p[i-1],p[i]-p[i-2],p[i+1]-p[i-1])<=1.0){count++;break}
    }};return count
}
internal func blockEdgePoints(s:BlockView,t:BlockView,shift:Float64,others:ArrayList<BlockView>,careful:Bool):Array<Float64>{
    let sl=s.x-s.bw/2.0;let sr=s.x+s.bw/2.0;let st=s.y-s.bh/2.0;let sb=s.y+s.bh/2.0
    let tl=t.x-t.bw/2.0;let tr=t.x+t.bw/2.0;let tt=t.y-t.bh/2.0;let tb=t.y+t.bh/2.0
    let x1=max(sl,tl);let x2=min(sr,tr);let y1=max(st,tt);let y2=min(sb,tb)
    let overX=x2-x1>6.0;let overY=y2-y1>6.0
    let right=if(t.x>s.x){1.0}else{-1.0};let down=if(t.y>s.y){1.0}else{-1.0}
    if(overX && overY){
        let forward=s.bw*s.bh<=t.bw*t.bh;let a=if(forward){s}else{t};let b=if(forward){t}else{s}
        let up=a.y-a.bh/2.0-(b.y-b.bh/2.0);let d=b.y+b.bh/2.0-(a.y+a.bh/2.0)
        let l=a.x-a.bw/2.0-(b.x-b.bw/2.0);let r=b.x+b.bw/2.0-(a.x+a.bw/2.0);let least=min(min(up,d),min(l,r))
        let p=if(least==d){[a.x,blockHitY(a,a.x,1.0),a.x,b.y+b.bh/2.0]}else if(least==up){[a.x,blockHitY(a,a.x,-1.0),a.x,b.y-b.bh/2.0]}
            else if(least==r){[blockHitX(a,a.y,1.0),a.y,b.x+b.bw/2.0,a.y]}else{[blockHitX(a,a.y,-1.0),a.y,b.x-b.bw/2.0,a.y]}
        return if(forward){p}else{[p[2],p[3],p[0],p[1]]}
    }
    if(overX){let margin=min(6.0,(x2-x1)/2.0);let x=min(max((x1+x2)/2.0+shift,x1+margin),x2-margin);return [x,blockHitY(s,x,down),x,blockHitY(t,x,-down)]}
    if(overY){let margin=min(6.0,(y2-y1)/2.0);let y=min(max((y1+y2)/2.0+shift,y1+margin),y2-margin);return [blockHitX(s,y,right),y,blockHitX(t,y,-right),y]}
    let across=[blockHitX(s,s.y,right),s.y,t.x,s.y,t.x,blockHitY(t,t.x,-down)]
    let along=[s.x,blockHitY(s,s.x,down),s.x,t.y,blockHitX(t,t.y,-right),t.y];let wide=abs(t.x-s.x)>=abs(t.y-s.y)
    var best=if(wide){across}else{along};if(!careful){return best};var least=blockHits(best,s,t,others);if(least==0){return best}
    let other=if(wide){along}else{across};let count=blockHits(other,s,t,others);if(count<least){least=count;best=other};if(least==0){return best}
    let (ax,ay)=blockBorder(s,t.x,t.y);let (bx,by)=blockBorder(t,s.x,s.y);let direct=[ax,ay,bx,by];return if(blockHits(direct,s,t,others)<least){direct}else{best}
}
internal class BlockPath {
    BlockPath(let d:String,let sx:Float64,let sy:Float64,let sdx:Float64,let sdy:Float64,
        let ex:Float64,let ey:Float64,let edx:Float64,let edy:Float64) {}
}
internal func blockTrace(p:Array<Float64>,start:Float64,end:Float64):BlockPath {
    let n=p.size;let sx=p[0];let sy=p[1];let ex=p[n-2];let ey=p[n-1]
    let dx=p[2]-sx;let dy=p[3]-sy;let first=sqrt(dx*dx+dy*dy);let bx=ex-p[n-4];let by=ey-p[n-3];let last=sqrt(bx*bx+by*by)
    let ax=dx/(if(first==0.0){1.0}else{first});let ay=dy/(if(first==0.0){1.0}else{first});let ux=bx/(if(last==0.0){1.0}else{last});let uy=by/(if(last==0.0){1.0}else{last})
    var st=start;var et=end;if(n==4 && st+et>first){let scale=first/(st+et);st*=scale;et*=scale};st=min(st,first);et=min(et,last)
    var d="M"+archPt(sx+ax*st,sy+ay*st)
    if(n==6){let r=max(0.0,min(8.0,min(first-st,last-et)));d+="L"+archPt(p[2]-ax*r,p[3]-ay*r)+"Q"+archPt(p[2],p[3])+" "+archPt(p[2]+ux*r,p[3]+uy*r)}
    d+="L"+archPt(ex-ux*et,ey-uy*et);return BlockPath(d,sx,sy,-ax,-ay,ex,ey,ux,uy)
}
internal func blockArc(v:BlockView,k:Int64):Array<Float64>{
    let hw=v.bw/2.0;let hh=v.bh/2.0;let radius=max(1.0,min(10.0+5.0*Float64(k-1),min(hw,hh)));let pi=3.141592653589793
    if(blockRound(v)){let px=v.x+hw*0.7071067811865476;let py=v.y-hw*0.7071067811865476;let half=2.0*asin(min(1.0,radius/(2.0*hw)))
        let angle={at:Float64=>atan2(v.y-hw*sin(at)-py,v.x+hw*cos(at)-px)};return [px,py,radius,angle(pi/4.0+half),angle(pi/4.0-half)]}
    if(v.shape=="diam"){let slope=atan2(hh,hw);return [v.x+hw/2.0,v.y-hh/2.0,radius,slope+pi,slope]}
    return [v.x+hw,v.y-hh,radius,pi,pi/2.0]
}
internal func blockLoop(v:BlockView,k:Int64,st:Float64,et:Float64):BlockPath {
    let a=blockArc(v,k);let r=a[2];let t0=a[3]+st/r;let t1=a[4]-et/r;let pi=3.141592653589793
    var sweep=t1-t0;while(sweep<=0.0){sweep+=2.0*pi};while(sweep>2.0*pi){sweep-=2.0*pi}
    let x0=a[0]+r*cos(t0);let y0=a[1]+r*sin(t0);let x1=a[0]+r*cos(t1);let y1=a[1]+r*sin(t1)
    let sx=a[0]+r*cos(a[3]);let sy=a[1]+r*sin(a[3]);let ex=a[0]+r*cos(a[4]);let ey=a[1]+r*sin(a[4])
    let sl=sqrt((sx-x0)*(sx-x0)+(sy-y0)*(sy-y0));let el=sqrt((ex-x1)*(ex-x1)+(ey-y1)*(ey-y1))
    return BlockPath("M"+archPt(x0,y0)+"A"+archPt(r,r)+" 0 "+(if(sweep>pi){"1"}else{"0"})+" 1 "+archPt(x1,y1),sx,sy,
        if(sl>0.0){(sx-x0)/sl}else{sin(a[3])},if(sl>0.0){(sy-y0)/sl}else{-cos(a[3])},ex,ey,if(el>0.0){(ex-x1)/el}else{-sin(a[4])},if(el>0.0){(ey-y1)/el}else{cos(a[4])})
}
