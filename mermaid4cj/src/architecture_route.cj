// Port routing, trim, and rounded path serialization from the renderer architecture/render.ts.
package mermaid4cj

import std.collection.ArrayList
import std.math.{abs, sqrt}

internal class ArchPort {
    ArchPort(var x: Float64,var y: Float64,let dx: Float64,let dy: Float64,
        var x0: Float64,var y0: Float64,var x1: Float64,var y1: Float64,var gap: Float64,var wire: Bool) {}
}
internal func archRoute(s: ArchPort,e: ArchPort): Array<Float64> {
    let sx=s.x; let sy=s.y; let ex=e.x; let ey=e.y
    let s1x=sx+s.dx*12.0; let s1y=sy+s.dy*12.0; let e1x=ex+e.dx*12.0; let e1y=ey+e.dy*12.0
    if (s.dx*e.dx+s.dy*e.dy==0.0) {
        let cx=if (s.dx!=0.0) {ex} else {sx}; let cy=if (s.dx!=0.0) {sy} else {ey}
        if ((cx-sx)*s.dx+(cy-sy)*s.dy>0.0 && (cx-ex)*e.dx+(cy-ey)*e.dy>0.0) { return [sx,sy,cx,cy,ex,ey] }
        return if (s.dx!=0.0) { [sx,sy,s1x,s1y,s1x,e1y,e1x,e1y,ex,ey] } else { [sx,sy,s1x,s1y,e1x,s1y,e1x,e1y,ex,ey] }
    }
    let sideways=s.dx!=0.0
    let offset=if (sideways) {ey-sy} else {ex-sx}
    if (s.dx == -e.dx && s.dy == -e.dy) {
        if ((ex-sx)*s.dx+(ey-sy)*s.dy>0.0) {
            if (abs(offset)<0.5) {return [sx,sy,ex,ey]}
            if (sideways) {
                let lo=if (s.dx>0.0) {s.x1} else {e.x1}; let hi=if (s.dx>0.0) {e.x0} else {s.x0}
                let mx=if (lo<hi) {(lo+hi)/2.0} else {(sx+ex)/2.0}; return [sx,sy,mx,sy,mx,ey,ex,ey]
            }
            let lo=if (s.dy>0.0) {s.y1} else {e.y1}; let hi=if (s.dy>0.0) {e.y0} else {s.y0}
            let my=if (lo<hi) {(lo+hi)/2.0} else {(sy+ey)/2.0}; return [sx,sy,sx,my,ex,my,ex,ey]
        }
    } else if (abs(offset)>=1.0) {
        if (sideways) {let x=if (s.dx>0.0) {max(sx,ex)+12.0} else {min(sx,ex)-12.0}; return [sx,sy,x,sy,x,ey,ex,ey]}
        let y=if (s.dy>0.0) {max(sy,ey)+12.0} else {min(sy,ey)-12.0}; return [sx,sy,sx,y,ex,y,ex,ey]
    }
    if (sideways) {
        let lane=if (s.y1+12.0<=e.y0) {(s.y1+e.y0)/2.0} else if (e.y1+12.0<=s.y0) {(e.y1+s.y0)/2.0} else {max(s.y1,e.y1)+12.0}
        return [sx,sy,s1x,sy,s1x,lane,e1x,lane,e1x,ey,ex,ey]
    }
    let lane=if (s.x1+12.0<=e.x0) {(s.x1+e.x0)/2.0} else if (e.x1+12.0<=s.x0) {(e.x1+s.x0)/2.0} else {max(s.x1,e.x1)+12.0}
    return [sx,sy,sx,s1y,lane,s1y,lane,e1y,ex,e1y,ex,ey]
}
internal func archSimplify(p: ArrayList<Float64>): Array<Float64> {
    let out=ArrayList<Float64>(); out.add(p[0]); out.add(p[1])
    var i: Int64=2
    while (i<p.size) {
        let x=p[i]; let y=p[i+1]; let n=out.size; i+=2
        let sameX=abs(x-out[n-2])<0.01; let sameY=abs(y-out[n-1])<0.01
        if (sameX && sameY) {continue}
        if (n>=4 && ((sameX && abs(out[n-4]-out[n-2])<0.01) || (sameY && abs(out[n-3]-out[n-1])<0.01))) {
            out[n-2]=x; out[n-1]=y
        } else {out.add(x); out.add(y)}
    }
    return out.toArray()
}
private func archLength(x: Float64,y: Float64): Float64 {return sqrt(x*x+y*y)}
internal func archPt(x: Float64,y: Float64): String {return chartNum(x)+","+chartNum(y)}
internal func archPath(points: Array<Float64>,s: Float64,e: Float64): String {
    let p=points.clone(); let n=p.size
    for ((at,toward,amount) in [(0,2,s),(n-2,n-4,e)]) {
        let dx=p[toward]-p[at]; let dy=p[toward+1]-p[at+1]; let length=archLength(dx,dy)
        let trim=min(amount,max(0.0,length-1.0))
        if (length>0.0 && trim>0.0) {p[at]+=dx/length*trim; p[at+1]+=dy/length*trim}
    }
    let d=StringBuilder(); d.append("M"+archPt(p[0],p[1])); var i: Int64=2
    while (i<n-2) {
        let ax=p[i]-p[i-2]; let ay=p[i+1]-p[i-1]; let bx=p[i+2]-p[i]; let by=p[i+3]-p[i+1]
        let before=archLength(ax,ay); let after=archLength(bx,by); let r=min(6.0,min(before,after)/2.0)
        if (r<0.5) {d.append("L"+archPt(p[i],p[i+1]))}
        else {d.append("L"+archPt(p[i]-ax/before*r,p[i+1]-ay/before*r)+"Q"+archPt(p[i],p[i+1])+" "+archPt(p[i]+bx/after*r,p[i+1]+by/after*r))}
        i+=2
    }
    d.append("L"+archPt(p[n-2],p[n-1])); return d.toString()
}
internal func archMarker(p: ArchPort): String {
    let dx = -p.dx; let dy = -p.dy; let x=p.x+p.dx*p.gap; let y=p.y+p.dy*p.gap
    let bx=x-dx*8.0; let by=y-dy*8.0
    return "<path class=\"mermaid4cj-marker\" d=\"M"+archPt(x,y)+"L"+archPt(bx-dy*3.36,by+dx*3.36)+"L"+archPt(bx+dy*3.36,by-dx*3.36)+"Z\" fill=\"var(--_l)\" stroke=\"none\"/>"
}
