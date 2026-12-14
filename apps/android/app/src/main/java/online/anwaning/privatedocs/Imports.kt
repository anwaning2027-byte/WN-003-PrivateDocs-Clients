package online.anwaning.privatedocs

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.ColorSpace
import android.graphics.ImageDecoder
import android.media.ExifInterface
import android.net.Uri
import android.provider.OpenableColumns
import java.io.File
import java.util.UUID

data class Pending(val name:String,val file:File,val original:Size,val systemDecode:Boolean)

object Imports {
    fun folder(c:Context)=File(c.cacheDir,"privatedocs-session").apply{mkdirs()}
    fun clean(c:Context){
        folder(c).listFiles()?.filter(File::isFile)?.forEach(File::delete)
        File(c.cacheDir,"privatedocs-share").listFiles()?.filter(File::isFile)?.forEach(File::delete)
    }
    fun snapshot(context:Context,uri:Uri,caps:Caps):Pending {
        val display=context.contentResolver.query(uri,arrayOf(OpenableColumns.DISPLAY_NAME),null,null,null)
            ?.use { if(it.moveToFirst())it.getString(0) else null } ?: "所选图片"
        val file=File(folder(context),UUID.randomUUID().toString())
        try {
            val input=context.contentResolver.openInputStream(uri) ?: throw CoreError(33)
            input.use{src->file.outputStream().use{dst->
                val buffer=ByteArray(32768)
                var total=0
                while(true){
                    val n=src.read(buffer); if(n<0)break
                    total+=n;if(total>caps.input)throw CoreError(22)
                    dst.write(buffer,0,n)
                }
            }}
            return inspect(file,display)
        }catch(e:Exception){file.delete();throw e}
    }
    fun sample(context:Context,key:String,caps:Caps):Pending {
        if(key !in setOf("document","employment","rental","chat"))throw CoreError(16)
        val file=File(folder(context),UUID.randomUUID().toString())
        context.assets.open("samples/$key.png").use{src->file.outputStream().use{src.copyTo(it)}}
        if(file.length()>caps.input){file.delete();throw CoreError(22)}
        return inspect(file,"虚构资料示例")
    }
    private fun inspect(file:File,name:String):Pending {
        val meta=BitmapFactory.Options().apply{inJustDecodeBounds=true}
        BitmapFactory.decodeFile(file.path,meta)
        val mime=meta.outMimeType ?: throw CoreError(18)
        val heic=mime=="image/heic"||mime=="image/heif"
        if(!heic&&mime !in setOf("image/jpeg","image/png","image/webp"))throw CoreError(16)
        val w=meta.outWidth;val h=meta.outHeight
        if(w<=0||h<=0)throw CoreError(18)
        val orientation=try{ExifInterface(file.path).getAttributeInt(ExifInterface.TAG_ORIENTATION,1)}catch(_:Exception){1}
        val swap=orientation in 5..8
        return Pending(name,file,if(swap)Size(h,w)else Size(w,h),heic)
    }
    fun ingest(p:Pending,allowed:Size?,caps:Caps,forMulti:Boolean):Triple<Source,Long,Bitmap> {
        val request=allowed ?: p.original
        if(!caps.fits(request))throw CoreError(22)
        val adapt=p.systemDecode||allowed!=null
        val id=if(adapt)0L else Kernel.open(p.file.readBytes())
        var session=id
        try {
            var alpha=false
            var file=p.file
            val image=ImageDecoder.decodeBitmap(ImageDecoder.createSource(p.file)){decoder,info,_->
                if(info.isAnimated)throw CoreError(17)
                decoder.allocator=ImageDecoder.ALLOCATOR_SOFTWARE
                decoder.setTargetColorSpace(ColorSpace.get(ColorSpace.Named.SRGB))
                if(allowed!=null)decoder.setTargetSize(allowed.width,allowed.height)
            }
            try {
                val size=Size(image.width,image.height)
                if(adapt && image.colorSpace?.isSrgb != true)throw CoreError(21)
                if(!caps.fits(size)||size.area*4>caps.raw)throw CoreError(22)
                val row=IntArray(image.width)
                val pixels=if(adapt)ByteArray((size.area*4).toInt())else null
                for(y in 0 until image.height){
                    image.getPixels(row,0,row.size,0,y,image.width,1)
                    for(x in row.indices){
                        val value=row[x]
                        if((value ushr 24)!=255)alpha=true
                        if(pixels!=null){
                            val i=(y*image.width+x)*4
                            pixels[i]=(value ushr 16).toByte();pixels[i+1]=(value ushr 8).toByte()
                            pixels[i+2]=value.toByte();pixels[i+3]=(value ushr 24).toByte()
                        }
                    }
                }
                if(pixels!=null){
                    session=Kernel.open(pixels,size)
                    if(forMulti){val job=Kernel.checked(Kernel.call(18,session,a=1,data=Plan(encoding=Encoding("png")).json().toString().encodeToByteArray()))[1]
                    try {
                        Kernel.checked(Kernel.call(10,job))
                        val png=Kernel.read(job).bytes
                        if(png.size>caps.input)throw CoreError(22)
                        file=File(p.file.parentFile,UUID.randomUUID().toString()+".png")
                        file.writeBytes(png)
                    }finally{Kernel.release(job)}}
                }
            }finally{image.recycle()}
            return Triple(Source(p.name,file,p.original,Kernel.info(session),alpha),session,Kernel.original(session))
        }catch(e:Exception){Kernel.release(session);throw e}
    }
}
