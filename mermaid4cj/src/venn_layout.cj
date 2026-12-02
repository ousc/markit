// the renderer venn/layout.ts: bisection of lens area, circle placement, label clearance.
package mermaid4cj
import std.collection.{ArrayList,HashMap}
import std.math.{abs,acos,sqrt,cos,sin,ceil,atan2}

internal class VennDisc {
    VennDisc(let id:String,var r:Float64){}
    var x=0.0;var y=0.0
}
private let vennPi=3.141592653589793
internal func vennLength(x:Float64,y:Float64):Float64{return sqrt(x*x+y*y)}
private func vennDistance(r:Float64,s:Float64,area:Float64):Float64{
    var lo=abs(r-s);var hi=r+s
    if(area<=0.0){return hi}
    if(area>=vennPi*min(r,s)*min(r,s)){return lo}
    for(_ in 0..48){
        let d=(lo+hi)/2.0
        let a=r*r*acos((d*d+r*r-s*s)/(2.0*d*r))+s*s*acos((d*d+s*s-r*r)/(2.0*d*s))-
            0.5*sqrt(max(0.0,(-d+r+s)*(d+r-s)*(d-r+s)*(d+r+s)))
        if(a>area){lo=d}else{hi=d}
    }
    return (lo+hi)/2.0
}
internal func vennSpot(cs:ArrayList<VennDisc>,inside:Array<Int64>,outside:Array<Int64>):(Float64,Float64,Float64){
    var cx=0.0;var cy=0.0;var smallest=cs[inside[0]]
    for(i in inside){let c=cs[i];cx+=c.x/Float64(inside.size);cy+=c.y/Float64(inside.size);if(c.r<smallest.r){smallest=c}}
    func margin(x:Float64,y:Float64,cut:Float64):Float64{
        var best=Float64.Max
        for(i in inside){let c=cs[i];best=min(best,c.r-vennLength(x-c.x,y-c.y));if(best<cut){return best}}
        for(i in outside){let c=cs[i];best=min(best,vennLength(x-c.x,y-c.y)-c.r);if(best<cut){return best}}
        return best
    }
    let r=smallest.r
    var x=cx;var y=cy;var best=margin(x,y,-Float64.Max);var off=0.0
    func consider(px:Float64,py:Float64):Bool{
        let m=margin(px,py,best-r*1e-9)
        if(m<=best-r*1e-9){return false}
        let d=vennLength(px-cx,py-cy)
        if(m>best+r*1e-9 || d<off-r*1e-9){x=px;y=py;off=d;best=m;return true}
        return false
    }
    for(gy in -10..=10){for(gx in -10..=10 where gx*gx+gy*gy<=100){consider(smallest.x+Float64(gx)*r/10.0,smallest.y+Float64(gy)*r/10.0)}}
    var step=r/10.0
    for(_ in 0..40){
        if(step<=r*1e-6){break}
        var moved=false
        for(k in 0..8){let a=Float64(k)*2.0*vennPi/8.0;if(consider(x+cos(a)*step,y+sin(a)*step)){moved=true}}
        if(!moved){step/=2.0}
    }
    return (x,y,best)
}
internal func vennCircles(model:VennData):ArrayList<VennDisc>{
    let discs=ArrayList<VennDisc>()
    let n=model.ids.size
    if(n==0){return discs}
    var biggest=0.0
    for(id in model.ids){biggest=max(biggest,model.sizes[id])}
    let widest=sqrt((if(biggest==0.0){10.0}else{biggest})/vennPi)
    for(id in model.ids){discs.add(VennDisc(id,max(sqrt(max(0.0,model.sizes[id])/vennPi),widest*0.3)))}
    if(n<2){return discs}
    let desired=HashMap<Int64,Float64>()
    for(s in model.entries where s.ids.size==2){
        let a=model.indices[s.ids[0]];let b=model.indices[s.ids[1]]
        if(a!=b){desired[min(a,b)*n+max(a,b)]=vennDistance(discs[a].r,discs[b].r,s.size)}
    }
    var triple=false
    for(s in model.entries where s.ids.size>=3){
        for(i in 0..s.ids.size){for(j in i+1..s.ids.size){
            let a=model.indices[s.ids[i]];let b=model.indices[s.ids[j]]
            let key=min(a,b)*n+max(a,b)
            if(a!=b && !desired.contains(key)){desired[key]=vennDistance(discs[a].r,discs[b].r,min(model.sizes[s.ids[i]],model.sizes[s.ids[j]])/4.0)}
        }}
        triple=triple || s.ids.size==3
    }
    let gap=widest*0.15
    func d(a:Int64,b:Int64):Float64{return desired.get(a*n+b) ?? (discs[a].r+discs[b].r+gap)}
    if(n==2){discs[1].x=d(0,1);return discs}
    if(n==3){
        var ab=d(0,1);var ac=d(0,2);var bc=d(1,2)
        for(_ in 0..40){
            let x=if(ab>0.0){(ab*ab+ac*ac-bc*bc)/(2.0*ab)}else{0.0}
            discs[1].x=ab;discs[2].x=max(-ac,min(ac,x));discs[2].y=sqrt(max(0.0,ac*ac-x*x))
            if(!triple){break}
            let (_,_,m)=vennSpot(discs,[0,1,2],Array<Int64>())
            if(m>widest*0.12){break}
            ab*=0.94;ac*=0.94;bc*=0.94
        }
        return discs
    }
    var total=0.0
    for(c in discs){total+=2.0*c.r+gap}
    for(i in 0..n){
        let c=discs[i]
        if(n<=64){let a=Float64(i)*2.0*vennPi/Float64(n)-vennPi/2.0;c.x=cos(a)*total/(2.0*vennPi);c.y=sin(a)*total/(2.0*vennPi)}
        else{let cols=Int64(ceil(sqrt(Float64(n))));c.x=Float64(i%cols)*(2.0*widest+gap);c.y=Float64(i/cols)*(2.0*widest+gap)}
    }
    for(_ in 0..min(300,3000000/(n*n))){
        let dx=Array<Float64>(n,{_=>0.0});let dy=Array<Float64>(n,{_=>0.0});let pulls=Array<Int64>(n,{_=>0})
        for(a in 0..n){for(b in a+1..n){
            var ux=discs[b].x-discs[a].x;var uy=discs[b].y-discs[a].y;var len=vennLength(ux,uy)
            let target=d(a,b)
            if(!desired.contains(a*n+b) && len>=target){continue}
            if(len<1e-9){ux=cos(Float64(a+b));uy=sin(Float64(a+b));len=1.0}
            let move=(len-target)/2.0/len
            dx[a]+=ux*move;dy[a]+=uy*move;dx[b]-=ux*move;dy[b]-=uy*move;pulls[a]++;pulls[b]++
        }}
        for(i in 0..n where pulls[i]>0){discs[i].x+=dx[i]/Float64(pulls[i]);discs[i].y+=dy[i]/Float64(pulls[i])}
    }
    return discs
}
private class VennCorner {
    VennCorner(let x:Float64,let y:Float64,let a:Int64,let b:Int64){}
}
internal func vennBoundary(cs:Array<VennDisc>):String{
    let points=ArrayList<VennCorner>()
    for(i in 0..cs.size){for(j in i+1..cs.size){
        let a=cs[i];let b=cs[j];let dx=b.x-a.x;let dy=b.y-a.y;let d=vennLength(dx,dy)
        if(d>=a.r+b.r || d<=abs(a.r-b.r)){continue}
        let along=(a.r*a.r-b.r*b.r+d*d)/(2.0*d);let up=sqrt(max(a.r*a.r-along*along,0.0))
        let mx=a.x+dx*along/d;let my=a.y+dy*along/d
        for(sign in [1.0,-1.0]){
            let x=mx+sign*up*dy/d;let y=my-sign*up*dx/d
            var inside=true
            for(k in 0..cs.size where k!=i && k!=j){if(vennLength(x-cs[k].x,y-cs[k].y)>cs[k].r*(1.0+1e-9)){inside=false;break}}
            if(inside){points.add(VennCorner(x,y,i,j))}
        }
    }}
    if(points.size<2){
        var small=cs[0];for(c in cs where c.r<small.r){small=c}
        for(c in cs where vennLength(c.x-small.x,c.y-small.y)+small.r>c.r*(1.0+1e-9)){return ""}
        let arc="A"+archPt(small.r,small.r)+" 0 1 1 "
        return "M"+archPt(small.x-small.r,small.y)+arc+archPt(small.x+small.r,small.y)+arc+archPt(small.x-small.r,small.y)+"Z"
    }
    var cx=0.0;var cy=0.0
    for(p in points){cx+=p.x/Float64(points.size);cy+=p.y/Float64(points.size)}
    for(i in 1..points.size){
        let p=points[i];let angle=atan2(p.y-cy,p.x-cx)
        var j=i
        while(j>0 && atan2(points[j-1].y-cy,points[j-1].x-cx)>angle){points[j]=points[j-1];j--}
        points[j]=p
    }
    let path=StringBuilder("M"+archPt(points[0].x,points[0].y))
    for(i in 0..points.size){
        let p=points[i];let q=points[(i+1)%points.size];var best=Float64.Max;var arc=""
        for(k in [p.a,p.b] where k==q.a || k==q.b){
            let c=cs[k];let start=atan2(p.y-c.y,p.x-c.x)
            var sweep=atan2(q.y-c.y,q.x-c.x)-start
            if(sweep<=0.0){sweep+=2.0*vennPi}
            let mx=c.x+c.r*cos(start+sweep/2.0);let my=c.y+c.r*sin(start+sweep/2.0)
            let width=vennLength(mx-(p.x+q.x)/2.0,my-(p.y+q.y)/2.0)
            if(width<best){best=width;arc="A"+archPt(c.r,c.r)+" 0 "+(if(sweep>vennPi){"1"}else{"0"})+" 1 "}
        }
        path.append((if(arc.isEmpty()){"L"}else{arc})+archPt(q.x,q.y))
    }
    return path.toString()+"Z"
}
