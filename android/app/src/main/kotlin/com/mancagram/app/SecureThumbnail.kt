package com.mancagram.app

import android.content.Context
import android.graphics.BitmapFactory
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.view.SurfaceHolder
import android.view.SurfaceView
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory

internal class SecureThumbnailFactory : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context: Context, viewId: Int, args: Any?): PlatformView =
        SecureThumbnail(context, args as ByteArray)
}

// A distinct secure layer, never FLAG_SECURE on the profile Activity.
// Hybrid composition keeps it out of Flutter's captured texture.
private class SecureThumbnail(context: Context, bytes: ByteArray) : PlatformView, SurfaceHolder.Callback {
    private val image = BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
    private val surface = SurfaceView(context).apply {
        setSecure(true)
        setZOrderMediaOverlay(true)
        holder.addCallback(this@SecureThumbnail)
    }
    override fun getView() = surface
    override fun surfaceCreated(holder: SurfaceHolder) = Unit
    override fun surfaceDestroyed(holder: SurfaceHolder) = Unit
    override fun surfaceChanged(holder: SurfaceHolder, format: Int, width: Int, height: Int) {
        if (!holder.surface.isValid || width <= 0 || height <= 0) return
        val canvas = holder.lockCanvas() ?: return
        try {
            canvas.drawColor(Color.BLACK)
            val bitmap = image ?: return
            val scale = maxOf(width.toFloat()/bitmap.width, height.toFloat()/bitmap.height)
            val x = (width - bitmap.width*scale)/2
            val y = (height - bitmap.height*scale)/2
            canvas.drawBitmap(bitmap, null, RectF(x,y,width-x,height-y), Paint(Paint.FILTER_BITMAP_FLAG))
        } finally {
            holder.unlockCanvasAndPost(canvas)
        }
    }
    override fun dispose() {
        surface.holder.removeCallback(this)
        image?.recycle()
    }
}
