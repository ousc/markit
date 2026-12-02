// Geometric intersections and relation endpoint placement from the renderer c4/route.ts.
package mermaid4cj
import std.math.{abs,sqrt}

internal class C4Route {
    var points=Array<Float64>();var lean=0.0;var d="";var sx=0.0;var sy=0.0;var ex=0.0;var ey=0.0;var dx=0.0;var dy=0.0
    var sdx=0.0;var sdy=0.0;var x0=0.0;var y0=0.0;var x1=0.0;var y1=0.0;var nx=0.0;var ny=0.0;var room=160.0
}
internal func c4HitRect(x0:Float64,y0:Float64,x1:Float64,y1:Float64,px:Float64,py:Float64,dx:Float64,dy:Float64):Float64 {
    var enter=0.0;var leave=1.0
    if (dx==0.0) {if(px<x0 || px>x1){return 2.0}} else {let a=(x0-px)/dx;let b=(x1-px)/dx;enter=max(enter,min(a,b));leave=min(leave,max(a,b))}
    if (dy==0.0) {if(py<y0 || py>y1){return 2.0}} else {let a=(y0-py)/dy;let b=(y1-py)/dy;enter=max(enter,min(a,b));leave=min(leave,max(a,b))}
    return if (enter<=leave) {enter} else {2.0}
}
private func c4HitEllipse(cx:Float64,cy:Float64,rx:Float64,ry:Float64,px:Float64,py:Float64,dx:Float64,dy:Float64):Float64 {
    let ux=dx/rx;let uy=dy/ry;let vx=(px-cx)/rx;let vy=(py-cy)/ry
    let a=ux*ux+uy*uy;let b=2.0*(ux*vx+uy*vy);let c=vx*vx+vy*vy-1.0;let disc=b*b-4.0*a*c
    if (a==0.0 || disc<0.0){return 2.0}
    let t=(-b-sqrt(disc))/(2.0*a);return if (t>=0.0 && t<=1.0){t} else if(c<=0.0){0.0}else{2.0}
}
internal func c4Hit(v:C4Box,px:Float64,py:Float64,qx:Float64,qy:Float64):Float64 {
    let x=v.x;let y=v.y;let w=v.w;let h=v.h;let dx=qx-px;let dy=qy-py
    if (v.form=="person") {return min(c4HitRect(x,y+26.0,x+w,y+h,px,py,dx,dy),c4HitEllipse(x+w/2.0,y+14.0,13.0,13.0,px,py,dx,dy))}
    if (v.form=="cyl") {let ry=min(12.0,max(6.0,w/14.0));return min(c4HitRect(x,y+ry,x+w,y+h-ry,px,py,dx,dy),min(
        c4HitEllipse(x+w/2.0,y+ry,w/2.0,ry,px,py,dx,dy),c4HitEllipse(x+w/2.0,y+h-ry,w/2.0,ry,px,py,dx,dy)))}
    if (v.form=="h-cyl") {let rx=min(12.0,h/4.0);return min(c4HitRect(x+rx,y,x+w-rx,y+h,px,py,dx,dy),min(
        c4HitEllipse(x+rx,y+h/2.0,rx,h/2.0,px,py,dx,dy),c4HitEllipse(x+w-rx,y+h/2.0,rx,h/2.0,px,py,dx,dy)))}
    return c4HitRect(x,y,x+w,y+h,px,py,dx,dy)
}
internal func c4Contains(a:C4Box,b:C4Box):Bool {return a.x<=b.x && a.y<=b.y && a.x+a.w>=b.x+b.w && a.y+a.h>=b.y+b.h}
private func c4Connect(a:C4Box,b:C4Box,shift:Float64):Array<Float64> {
    let ax=a.x+a.w/2.0;let ay=a.y+a.h/2.0;let bx=b.x+b.w/2.0;let by=b.y+b.h/2.0
    let down=c4Contains(a,b)
    if (down || c4Contains(b,a)) {
        let outer=if(down){a}else{b};let inner=if(down){b}else{a};let ix=inner.x+inner.w/2.0;let iy=inner.y+inner.h/2.0
        let l=inner.x-outer.x;let r=outer.x+outer.w-inner.x-inner.w;let t=inner.y-outer.y;let bot=outer.y+outer.h-inner.y-inner.h
        let least=min(min(l,r),min(t,bot))
        let ox=if(least==l){outer.x}else if(least==r){outer.x+outer.w}else{ix}
        let oy=if(least==l || least==r){iy}else if(least==bot){outer.y+outer.h}else{outer.y}
        let part=min(c4Hit(inner,ox,oy,ix,iy),1.0);let mx=ox+(ix-ox)*part;let my=oy+(iy-oy)*part
        return if(down){[ox,oy,mx,my]}else{[mx,my,ox,oy]}
    }
    var px=ax;var py=ay;var qx=bx;var qy=by;let x0=max(a.x,b.x);let x1=min(a.x+a.w,b.x+b.w);let y0=max(a.y,b.y);let y1=min(a.y+a.h,b.y+b.h)
    if (x0<x1) {px=(x0+x1)/2.0;qx=px} else if(y0<y1) {py=(y0+y1)/2.0;qy=py}
    let length=sqrt((qx-px)*(qx-px)+(qy-py)*(qy-py));let norm=if(length==0.0){1.0}else{length};let nx= -(qy-py)/norm*shift;let ny=(qx-px)/norm*shift
    var ta=c4Hit(a,qx+nx,qy+ny,px+nx,py+ny);var tb=c4Hit(b,px+nx,py+ny,qx+nx,qy+ny)
    if(ta<=1.0 && tb<=1.0){px+=nx;py+=ny;qx+=nx;qy+=ny}
    else{px=ax;py=ay;qx=bx;qy=by;ta=min(1.0,c4Hit(a,qx,qy,px,py));tb=min(1.0,c4Hit(b,px,py,qx,qy))}
    return [qx+(px-qx)*ta,qy+(py-qy)*ta,px+(qx-px)*tb,py+(qy-py)*tb]
}
internal func c4Route(a:C4Box,b:C4Box,same:Bool,shift:Float64,start:Bool,end:Bool):C4Route {
    let r=C4Route();let st=if(start){7.0}else{0.0};let et=if(end){7.0}else{0.0}
    if(same) {
        let spread=min(a.h/2.0-4.0,10.0);let len=sqrt(784.0+spread*spread);let ux=28.0/len;let uy=spread/len;let x=a.x+a.w;let cy=a.y+a.h/2.0
        r.d="M"+archPt(x+ux*st,cy-spread-uy*st)+"C"+archPt(x+28.0,cy-spread*2.0)+" "+archPt(x+28.0,cy+spread*2.0)+" "+archPt(x+ux*et,cy+spread+uy*et)
        r.sx=x;r.sy=cy-spread;r.sdx = -ux;r.sdy=uy;r.ex=x;r.ey=cy+spread;r.dx = -ux;r.dy = -uy;r.x0=x+32.0;r.x1=x+32.0;r.y0=cy;r.y1=cy;r.nx=1.0;r.room=64.0
        return r
    }
    let p=c4Connect(a,b,shift);r.points=p;r.sx=p[0];r.sy=p[1];r.ex=p[2];r.ey=p[3];let dx=r.ex-r.sx;let dy=r.ey-r.sy;let length=sqrt(dx*dx+dy*dy)
    let norm=if(length==0.0){1.0}else{length};r.dx=dx/norm;r.dy=dy/norm;r.sdx = -r.dx;r.sdy = -r.dy
    r.d="M"+archPt(r.sx+r.dx*st,r.sy+r.dy*st)+"L"+archPt(r.ex-r.dx*et,r.ey-r.dy*et)
    r.x0=r.sx;r.y0=r.sy;r.x1=r.ex;r.y1=r.ey
    if (shift!=0.0) {r.nx = -r.dy;r.ny=r.dx};r.room=if(abs(r.dx)>abs(r.dy)){88.0}else{160.0}
    return r
}
