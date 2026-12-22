package dev.ritm

import android.content.ContentResolver
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.media.ExifInterface
import android.net.Uri
import java.io.ByteArrayOutputStream

/** Decode only a screen-sized sample. JPEG re-encoding drops the source metadata. */
internal object ProfilePhoto {
    fun read(resolver:ContentResolver,uri:Uri):ByteArray {
        require(uri.scheme=="content")
        fun stream()=requireNotNull(resolver.openInputStream(uri))
        val options=BitmapFactory.Options().apply { inJustDecodeBounds=true }
        stream().use { BitmapFactory.decodeStream(it,null,options) }
        val longest=maxOf(options.outWidth,options.outHeight)
        require(longest in 1..100000 && minOf(options.outWidth,options.outHeight)>0)
        options.inJustDecodeBounds=false
        while(longest/options.inSampleSize.coerceAtLeast(1)>1600)
            options.inSampleSize=options.inSampleSize.coerceAtLeast(1)*2
        val orientation=runCatching {
            stream().use { ExifInterface(it).getAttributeInt(ExifInterface.TAG_ORIENTATION,1) }
        }.getOrDefault(1)
        val matrix=Matrix().apply {
            when(orientation){
                2 -> setScale(-1f,1f)
                3 -> setRotate(180f)
                4 -> setScale(1f,-1f)
                5,7 -> { setRotate(if(orientation==5)90f else -90f);postScale(-1f,1f) }
                6 -> setRotate(90f)
                8 -> setRotate(-90f)
            }
        }
        val raw=stream().use { requireNotNull(BitmapFactory.decodeStream(it,null,options)) }
        val corrected=Bitmap.createBitmap(raw,0,0,raw.width,raw.height,matrix,true)
        return try{
            ByteArrayOutputStream().use { out ->
                check(corrected.compress(Bitmap.CompressFormat.JPEG,93,out))
                out.toByteArray()
            }
        }finally{
            corrected.recycle()
            if(raw!==corrected)raw.recycle()
        }
    }
}
