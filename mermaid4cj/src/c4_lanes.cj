// Occupied routing lanes, frame crossings and detours from the renderer c4/route.ts.
package mermaid4cj

import std.collection.{ArrayList,HashMap}
import std.math.abs

private func c4Sign(n:Float64):Float64 {return if(n==0.0){0.0}else if(n<0.0){-1.0}else{1.0}}
private class C4Detour {
    C4Detour(let p:Array<Float64>,let upright:Bool,let aSide:Int64,let bSide:Int64,let step:Int64) {}
}
internal class C4Lanes {
    // Each run stores its fixed coordinate and the two endpoints along the other axis.
    private let lines=Array<ArrayList<Array<Float64>>>(2,{_=>ArrayList<Array<Float64>>()})
    private let frames=Array<ArrayList<Array<Float64>>>(2,{_=>ArrayList<Array<Float64>>()})
    private let claims=HashMap<String,ArrayList<(Int64,Float64)>>()
    var squeezed:Int64=0
    func frame(b:C4Box):Unit {
        frames[0].add([b.x,b.y,b.y+b.h]);frames[0].add([b.x+b.w,b.y,b.y+b.h])
        frames[1].add([b.y,b.x,b.x+b.w]);frames[1].add([b.y+b.h,b.x,b.x+b.w])
    }
    private func clearLane(up:Bool,at:Float64,p0:Float64,p1:Float64):Bool {
        let i:Int64=if(up){0}else{1};let lo=min(p0,p1);let hi=max(p0,p1)
        for ((runs,gap) in [(lines[i],6.0),(frames[i],3.0)]) {
            for(r in runs where abs(r[0]-at)<gap && r[1]<hi && r[2]>lo){return false}
        };return true
    }
    private func crossings(p:Array<Float64>):Int64 {
        var count:Int64=0
        for(i in 2..p.size:2) {
            let up=p[i]==p[i-2];let at=if(up){p[i]}else{p[i+1]}
            let aa=if(up){p[i-1]}else{p[i-2]};let bb=if(up){p[i+1]}else{p[i]}
            for(r in lines[if(up){1}else{0}] where r[0]>min(aa,bb) && r[0]<max(aa,bb) && r[1]<at && r[2]>at){count++}
        };return count
    }
    private func take(p:Array<Float64>):Unit {
        for(i in 2..p.size:2) {
            if(p[i]==p[i-2]){lines[0].add([p[i],min(p[i-1],p[i+1]),max(p[i-1],p[i+1])])}
            else if(p[i+1]==p[i-1]){lines[1].add([p[i+1],min(p[i-2],p[i]),max(p[i-2],p[i])])}
        }
    }
    private func ports(b:C4Box,side:Int64,want:Float64,lo:Float64,hi:Float64):Array<Float64> {
        let out=ArrayList<Float64>();let key=b.item.kind+":"+b.item.alias
        for(k in 0..9) {
            let at=want+(if(k%2==1){1.0}else{-1.0})*Float64((k+1)/2)*12.0
            if(at<lo || at>hi){continue}
            var clear=true
            if(let Some(used) <- claims.get(key)){for((s,v) in used where s==side && abs(v-at)<12.0){clear=false;break}}
            if(clear){out.add(at);if(out.size==4){break}}
        }
        if(out.isEmpty()){out.add(want)};return out.toArray()
    }
    private func claim(b:C4Box,side:Int64,at:Float64):Unit {
        let key=b.item.kind+":"+b.item.alias;if(!claims.contains(key)){claims[key]=ArrayList<(Int64,Float64)>()};claims[key].add((side,at))
    }
    private func clearOf(p:Array<Float64>,others:ArrayList<C4Box>,a:C4Box,b:C4Box):Bool {
        for(o in others where !refEq(o,a) && !refEq(o,b)) {for(i in 2..p.size:2) {
            if(c4HitRect(o.x,o.y,o.x+o.w,o.y+o.h,p[i-2],p[i-1],p[i]-p[i-2],p[i+1]-p[i-1])<=1.0){return false}
        }};return true
    }
    private func bent(v:C4Detour,a:C4Box,b:C4Box,start:Bool,end:Bool):C4Route {
        let p=v.p;let r=C4Route();let n=p.size
        let sx=c4Sign(p[2]-p[0]);let sy=c4Sign(p[3]-p[1]);let ex=c4Sign(p[n-2]-p[n-4]);let ey=c4Sign(p[n-1]-p[n-3])
        let st=if(start){7.0}else{0.0};let et=if(end){7.0}else{0.0};let path=StringBuilder()
        path.append("M"+archPt(p[0]+sx*st,p[1]+sy*st))
        for(i in 2..n-2:2) {
            let x=p[i];let y=p[i+1];let ix=c4Sign(x-p[i-2]);let iy=c4Sign(y-p[i-1]);let ox=c4Sign(p[i+2]-x);let oy=c4Sign(p[i+3]-y)
            let radius=min(8.0,min(abs(x-p[i-2]+y-p[i-1]),abs(p[i+2]-x+p[i+3]-y))/2.0)
            path.append((if(ix!=0.0){"H"+chartNum(x-ix*radius)}else{"V"+chartNum(y-iy*radius)})+"Q"+archPt(x,y)+" "+archPt(x+ox*radius,y+oy*radius))
        }
        path.append(if(ex!=0.0){"H"+chartNum(p[n-2]-ex*et)}else{"V"+chartNum(p[n-1]-ey*et)})
        r.d=path.toString();r.sx=p[0];r.sy=p[1];r.sdx = -sx;r.sdy = -sy;r.ex=p[n-2];r.ey=p[n-1];r.dx=ex;r.dy=ey
        r.x0=p[2];r.y0=p[3];r.x1=p[4];r.y1=p[5];r.room=if(v.upright){88.0}else{160.0};r.points=p
        take(p);claim(a,v.aSide,if(v.aSide<2){p[1]}else{p[0]});claim(b,v.bSide,if(v.bSide<2){p[7]}else{p[6]})
        return r
    }
    private func elbow(a:C4Box,b:C4Box,others:ArrayList<C4Box>):?C4Detour {
        let ax=a.x+a.w/2.0;let ay=a.y+a.h/2.0;let bx=b.x+b.w/2.0;let by=b.y+b.h/2.0
        var best:?C4Detour=None;var cost=Float64.Max
        for(up in [true,false]) {
            let low=if(up){min(a.x+a.w,b.x+b.w)}else{min(a.y+a.h,b.y+b.h)};let high=if(up){max(a.x,b.x)}else{max(a.y,b.y)}
            if(low>high){continue}
            let side:Int64=if(up){if(bx>ax){1}else{0}}else{if(by>ay){3}else{2}}
            let rev=if(side%2==1){side-1}else{side+1}
            let direction=if(up){c4Sign(by-ay)}else{c4Sign(bx-ax)}
            let aa=if(up){ports(a,side,ay+direction*a.h/4.0,a.y+8.0,a.y+a.h-8.0)}else{ports(a,side,ax+direction*a.w/4.0,a.x+8.0,a.x+a.w-8.0)}
            let bb=if(up){ports(b,rev,by-direction*b.h/4.0,b.y+8.0,b.y+b.h-8.0)}else{ports(b,rev,bx-direction*b.w/4.0,b.x+8.0,b.x+b.w-8.0)}
            var found=false
            for(v0 in aa where !found){for(v1 in bb where !found){for(k in 0..9){
                let lane=(low+high)/2.0+(if(k%2==1){1.0}else{-1.0})*Float64((k+1)/2)*max(7.0,(high-low)/4.0)
                if(lane<low+6.0 || lane>high-6.0){continue}
                let p=if(up){[lane+(ax-lane)*min(1.0,c4Hit(a,lane,v0,ax,v0)),v0,lane,v0,lane,v1,lane+(bx-lane)*min(1.0,c4Hit(b,lane,v1,bx,v1)),v1]}
                    else{[v0,lane+(ay-lane)*min(1.0,c4Hit(a,v0,lane,v0,ay)),v0,lane,v1,lane,v1,lane+(by-lane)*min(1.0,c4Hit(b,v1,lane,v1,by))]}
                if(!clearOf(p,others,a,b)){continue}
                var clear=true;var trial=Float64(crossings(p))*1000000.0
                for(i in 2..p.size:2){let v=p[i]==p[i-2];if(!clearLane(v,if(v){p[i]}else{p[i+1]},if(v){p[i-1]}else{p[i-2]},if(v){p[i+1]}else{p[i]})){clear=false;break}
                    trial+=abs(p[i]-p[i-2])+abs(p[i+1]-p[i-1])}
                if(clear && trial<cost){cost=trial;best=C4Detour(p,up,side,rev,0);found=true;break}
            }}}
        };return best
    }
    func route(a:C4Box,b:C4Box,shift:Float64,start:Bool,end:Bool,others:ArrayList<C4Box>,careful:Bool):C4Route {
        let base=c4Route(a,b,refEq(a,b),shift,start,end)
        if(refEq(a,b)){return base}
        let up=base.sx==base.ex;let horizontal=base.sy==base.ey
        let blockers=ArrayList<C4Box>()
        if(careful && !c4Contains(a,b) && !c4Contains(b,a)){
            for(node in others where !refEq(node,a) && !refEq(node,b) && c4HitRect(node.x,node.y,node.x+node.w,node.y+node.h,base.sx,base.sy,base.ex-base.sx,base.ey-base.sy)<=1.0){blockers.add(node)}
        }
        if(!blockers.isEmpty() && !up && !horizontal){
            if(let Some(way) <- elbow(a,b,others)){return bent(way,a,b,start,end)};squeezed++
        }
        if(blockers.isEmpty() || (!up && !horizontal)) {if(up || horizontal){take(base.points)};return base}
        let ax=a.x+a.w/2.0;let ay=a.y+a.h/2.0;let bx=b.x+b.w/2.0;let by=b.y+b.h/2.0;let toward=if(up){c4Sign(by-ay)}else{c4Sign(bx-ax)}
        let natural=if(up){base.ey>base.sy}else{base.ex<base.sx}
        blockers.add(a);blockers.add(b)
        let ways=ArrayList<C4Detour>();let outside=ArrayList<Bool>()
        for(forward in [natural,!natural]){
            var lane=if(forward){-Float64.Max}else{Float64.Max}
            for(o in blockers){let lo=if(up){o.x}else{o.y};let hi=lo+(if(up){o.w}else{o.h});lane=if(forward){max(lane,hi)}else{min(lane,lo)}}
            let lo=if(up){min(a.y,b.y)}else{min(a.x,b.x)};let hi=if(up){max(a.y+a.h,b.y+b.h)}else{max(a.x+a.w,b.x+b.w)}
            var out=true
            for(o in others where !refEq(o,a) && !refEq(o,b)){
                let near=if(up){o.y<hi && o.y+o.h>lo}else{o.x<hi && o.x+o.w>lo};let startAt=if(up){o.x}else{o.y}
                if(near && (if(forward){startAt+(if(up){o.w}else{o.h})>lane}else{startAt<lane})){out=false;break}
            };outside.add(out)
            let sign=if(forward){1.0}else{-1.0};let side:Int64=if(up){if(forward){1}else{0}}else{if(forward){3}else{2}}
            let p0=if(up){ports(a,side,ay+toward*a.h/4.0,a.y+8.0,a.y+a.h-8.0)[0]}else{ports(a,side,ax+toward*a.w/4.0,a.x+8.0,a.x+a.w-8.0)[0]}
            let p1=if(up){ports(b,side,by-toward*b.h/4.0,b.y+8.0,b.y+b.h-8.0)[0]}else{ports(b,side,bx-toward*b.w/4.0,b.x+8.0,b.x+b.w-8.0)[0]}
            var best=Array<Float64>();var step:Int64=5
            for(k in 0..5){let at=lane+sign*(20.0+Float64(k)*7.0)
                let p=if(up){[at+(ax-at)*min(c4Hit(a,at,p0,ax,p0),1.0),p0,at,p0,at,p1,at+(bx-at)*min(c4Hit(b,at,p1,bx,p1),1.0),p1]}
                    else{[p0,at+(ay-at)*min(c4Hit(a,p0,at,p0,ay),1.0),p0,at,p1,at,p1,at+(by-at)*min(c4Hit(b,p1,at,p1,by),1.0)]}
                if(k==0){best=p};if(!clearOf(p,others,a,b)){continue};best=p
                if(clearLane(up,at,p0,p1)){step=k;break}
            };ways.add(C4Detour(best,up,side,side,step))
        }
        let other=outside[1] && !outside[0] || (outside[0]==outside[1] && crossings(ways[1].p)*8+ways[1].step < crossings(ways[0].p)*8+ways[0].step)
        let choice=ways[if(other){1}else{0}];if(choice.step>4){squeezed++}
        let r=bent(choice,a,b,start,end);if(up){r.nx=if(natural!=other){1.0}else{-1.0};r.lean=30.0};return r
    }
}
