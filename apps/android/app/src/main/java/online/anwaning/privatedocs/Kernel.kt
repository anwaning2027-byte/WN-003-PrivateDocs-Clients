package online.anwaning.privatedocs

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import kotlinx.coroutines.asCoroutineDispatcher
import kotlinx.coroutines.withContext
import java.util.concurrent.Executors

internal object NativeTransport {
    init { System.loadLibrary("privatedocs_client") }
    external fun invoke(op:Int,id:Long,a:Int,b:Int,c:Int,data:ByteArray?,paths:Array<String>?,directory:String?):LongArray?
    external fun copy(id:Long,slot:Int,length:Int):ByteArray?
}
object Kernel {
    private val dispatcher=Executors.newSingleThreadExecutor().asCoroutineDispatcher()
    suspend fun <T> work(block:()->T):T=withContext(dispatcher){block()}
    fun call(op:Int,id:Long=0,a:Int=0,b:Int=0,c:Int=0,data:ByteArray?=null,paths:Array<String>?=null,directory:String?=null):LongArray =
        NativeTransport.invoke(op,id,a,b,c,data,paths,directory) ?: throw CoreError(22)
    fun checked(r:LongArray):LongArray {if(r[0]!=0L)throw CoreError(r[0].toInt());return r}
    fun caps():Caps {
        val r=checked(call(0))
        if(r[7].toInt() shr 16 != 1)throw CoreError(24)
        return Caps(r[1].toInt(),r[2],r[3].toInt(),r[4].toInt(),r[5].toInt(),r[6].toInt())
    }
    fun open(bytes:ByteArray,raw:Size?=null):Long {
        if(bytes.isEmpty() || raw!=null &&
            (raw.width<=0 || raw.height<=0 || raw.area!=bytes.size.toLong()/4 || bytes.size%4!=0))
            throw CoreError(1)
        val handle=checked(if(raw==null)call(1,data=bytes)
            else call(2,a=raw.width,b=raw.height,c=0,data=bytes))[1]
        if(handle==0L)throw CoreError(37)
        return handle
    }
    fun info(id:Long):Size {val r=checked(call(3,id));return Size(r[2].toInt(),r[3].toInt())}
    fun edit(id:Long,plan:Plan,reset:Boolean=false){checked(call(4,id,a=if(reset)1 else 2,data=plan.json().toString().encodeToByteArray()))}
    fun prepare(id:Long,mode:Int)=checked(call(7,id,a=mode,b=if(mode==1)0 else 960))[1]
    fun release(id:Long){if(id!=0L)call(17,id)}
    fun cancel(id:Long){if(id!=0L)call(14,id)}
    fun poll(id:Long):Progress {
        if(id==0L)return Progress()
        val r=call(13,id)
        return Progress(r[0].toInt(),r[1].toInt(),r[2].toInt(),r[3].toInt(),r[4].toInt(),r[5].toInt())
    }
    fun read(id:Long,slot:Int=0):Product{
        val r=checked(call(15,id,a=slot))
        if(r[4]<=0 || r[4]>caps().pdf)throw CoreError(22)
        val bytes=NativeTransport.copy(id,slot,r[4].toInt()) ?: throw CoreError(30)
        return Product(r[1].toInt(),Size(r[2].toInt(),r[3].toInt()),r[5].toInt(),bytes)
    }
    fun original(id:Long):Bitmap{
        val job=checked(call(18,id,a=2,b=960,data=Plan(encoding=Encoding("png")).json().toString().encodeToByteArray()))[1]
        return try {checked(call(10,job)); bitmap(read(job)) ?: throw CoreError(30)} finally{release(job)}
    }
    fun bitmap(p:Product):Bitmap? {
        if(p.format!=4)return BitmapFactory.decodeByteArray(p.bytes,0,p.bytes.size)
        if(p.size.width<=0 || p.size.height<=0 || p.size.area*4!=p.bytes.size.toLong())return null
        val colors=IntArray(p.bytes.size/4)
        for(i in colors.indices){
            val k=i*4
            colors[i]=((p.bytes[k+3].toInt() and 255) shl 24) or ((p.bytes[k].toInt() and 255) shl 16) or
                ((p.bytes[k+1].toInt() and 255) shl 8) or (p.bytes[k+2].toInt() and 255)
        }
        return Bitmap.createBitmap(colors,p.size.width,p.size.height,Bitmap.Config.ARGB_8888)
    }
}
