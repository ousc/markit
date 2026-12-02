package mermaid4cj

import std.collection.ArrayList

// the renderer’s mulberry32 step, with JavaScript's 32-bit wrap at each multiply.
private func cyRandom(seed: Int64): Float64 {
    let mask: UInt64 = 0xffffffff
    var t = UInt64((seed + 0x6d2b79f5) & 0xffffffff)
    t = ((t ^ (t >> 15)) * (t | 1)) & mask
    t = t ^ ((t + (((t ^ (t >> 7)) * (t | 61)) & mask)) & mask)
    return Float64((t ^ (t >> 14)) & mask) / 4294967296.0
}

internal func cySeed(id: String): Int64 {
    var hash: Int64 = 0
    for(r in id.runes()) {
        let value=Int64(UInt32(r))
        if(value>0xffff) {
            hash=(hash*31+0xd800+((value-0x10000)>>10)) & 0xffffffff
            hash=(hash*31+0xdc00+((value-0x10000)&0x3ff)) & 0xffffffff
        } else { hash=(hash*31+value) & 0xffffffff }
    }
    return hash
}

internal func cyWave(from:Float64,to:Float64,center:Float64,seed:Int64,vertical:Bool,pinStart:Bool,pinEnd:Bool):Array<Float64> {
    let along=Array<Float64>(5,{i=>from+Float64(i)*(to-from)/4.0})
    let pointStep: Int64=if(vertical){17}else{23}
    let controlStep: Int64=if(vertical){31}else{37}
    let shift: Int64=if(vertical){7}else{11}
    let across=Array<Float64>(5,{i=>if((i==0 && pinStart)||(i==4 && pinEnd)){center}else{center+cyRandom(seed+i*pointStep)*16.0-8.0}})
    let out=ArrayList<Float64>()
    out.add(if(vertical){across[0]}else{along[0]});out.add(if(vertical){along[0]}else{across[0]})
    for(i in 0..4) {
        let mid=(along[i]+along[i+1])/2.0
        let offset=12.0*(if(i%2==0){1.0}else{-1.0})*cyRandom(seed+i*controlStep+shift)
        if(vertical){for(value in [across[i]+offset,mid,across[i+1]-offset,mid,across[i+1],along[i+1]]){out.add(value)}}
        else{for(value in [mid,across[i]+offset,mid,across[i+1]-offset,along[i+1],across[i+1]]){out.add(value)}}
    }
    return out.toArray()
}

internal func cyForward(c:Array<Float64>):String {
    let out=StringBuilder();var i:Int64=2
    while(i<c.size){out.append("C"+relPt(c[i],c[i+1])+" "+relPt(c[i+2],c[i+3])+" "+relPt(c[i+4],c[i+5]));i+=6}
    return out.toString()
}

internal func cyBackward(c:Array<Float64>):String {
    let out=StringBuilder();var i=c.size-6
    while(i>=2){out.append("C"+relPt(c[i+2],c[i+3])+" "+relPt(c[i],c[i+1])+" "+relPt(c[i-2],c[i-1]));i-=6}
    return out.toString()
}

internal func cyPath(c:Array<Float64>):String {return "M"+relPt(c[0],c[1])+cyForward(c)}
