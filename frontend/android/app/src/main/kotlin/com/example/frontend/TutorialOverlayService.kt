package com.example.frontend

import android.animation.ValueAnimator
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.graphics.*
import android.graphics.Paint.Align
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.view.animation.DecelerateInterpolator
import androidx.core.app.NotificationCompat
import org.json.JSONArray

class TutorialOverlayService : Service() {

    private var windowManager: WindowManager? = null
    private var visualOverlay: VisualOverlayView? = null
    private var navButtonView: NavButtonView? = null
    private var closeButtonView: CloseButtonView? = null
    private var screenW = 0
    private var screenH = 0
    private var savedStepsJson = "[]"
    private var statusBarH = 0
    private var isSearching = false

    companion object {
        private var instance: TutorialOverlayService? = null
        private const val CHANNEL_ID = "tutorial_overlay"
        private const val NOTIFICATION_ID = 1001

        fun advanceStep() {
            instance?.handler?.post {
                instance?.visualOverlay?.advanceStepExternally()
            }
        }

        fun stop() {
            instance?.stopSelf()
        }

        fun updateTargetRect(left: Int, top: Int, right: Int, bottom: Int) {
            instance?.handler?.post {
                instance?.visualOverlay?.updateTargetRect(left, top, right, bottom)
            }
        }
    }

    private val handler = Handler(Looper.getMainLooper())

    override fun onCreate() {
        super.onCreate()
        instance = this
        createNotificationChannel()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val pendingIntent = PendingIntent.getActivity(
            this, 0,
            packageManager.getLaunchIntentForPackage(packageName),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )

        val notification = NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("AI 教程引导")
            .setContentText("正在引导操作...")
            .setSmallIcon(android.R.drawable.ic_menu_edit)
            .setContentIntent(pendingIntent)
            .setOngoing(true)
            .build()

        startForeground(NOTIFICATION_ID, notification)

        windowManager = getSystemService(WINDOW_SERVICE) as WindowManager
        screenW = windowManager!!.currentWindowMetrics.bounds.width()
        screenH = windowManager!!.currentWindowMetrics.bounds.height()
        statusBarH = resources.getIdentifier("status_bar_height", "dimen", "android")
            .takeIf { it > 0 }?.let { resources.getDimensionPixelSize(it) } ?: 0
        android.util.Log.d("A11y", "screen=($screenW, $screenH), statusBarH=$statusBarH")

        val stepsJson = intent?.getStringExtra("steps") ?: "[]"

        addVisualOverlay(stepsJson)
        addCloseButton()

        return START_NOT_STICKY
    }

    private fun addVisualOverlay(json: String) {
        savedStepsJson = json
        visualOverlay = VisualOverlayView(this, json, screenW, screenH)
        visualOverlay!!.onStepChanged = { index, total ->
            navButtonView?.updateState(index, total)
        }
        visualOverlay!!.onAllStepsDone = {
            stopSelf()
        }
        visualOverlay!!.onFindRequested = { text, desc ->
            doFind(text, desc)
        }

        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.MATCH_PARENT,
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            else
                WindowManager.LayoutParams.TYPE_PHONE,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
            PixelFormat.TRANSLUCENT
        )
        params.gravity = Gravity.TOP or Gravity.START
        windowManager!!.addView(visualOverlay, params)
        addNavButton()

        handler.postDelayed({ autoFindCurrent() }, 1500)
    }

    private fun autoFindCurrent() {
        val txt = visualOverlay?.currentTargetText() ?: ""
        val desc = visualOverlay?.currentTargetDesc() ?: ""
        if (txt.isNotBlank() || desc.isNotBlank()) {
            doFind(txt, desc)
        }
    }

    private fun doFind(targetText: String, targetDesc: String) {
        visualOverlay?.searchGeneration = (visualOverlay?.searchGeneration ?: 0) + 1
        val gen = visualOverlay?.searchGeneration ?: 0
        android.util.Log.d("A11y", "doFind gen=$gen: text='$targetText', desc='$targetDesc'")
        scheduleFindAttempt(targetText, targetDesc, 0, gen)
    }

    private fun scheduleFindAttempt(targetText: String, targetDesc: String, attempt: Int, generation: Int) {
        val currentGen = visualOverlay?.searchGeneration ?: 0
        if (generation != currentGen) {
            android.util.Log.d("A11y", "Find: generation mismatch ($generation vs $currentGen), cancelled")
            return
        }
        if (attempt >= 20) {
            android.util.Log.d("A11y", "Find: $attempt attempts, pausing 5s then retry")
            isSearching = false
            handler.postDelayed({
                if (visualOverlay?.isValidTarget != true) {
                    val gen2 = visualOverlay?.searchGeneration ?: 0
                    scheduleFindAttempt(targetText, targetDesc, 0, gen2)
                }
            }, 5000)
            return
        }
        isSearching = true
        val delay = if (attempt == 0) 0L else 300L
        handler.postDelayed({
            if (generation != (visualOverlay?.searchGeneration ?: 0)) return@postDelayed
            var rect: android.graphics.Rect? = null
            if (targetText.isNotBlank()) {
                rect = TutorialAccessibilityService.findNodeByText(targetText)
            }
            if (rect == null && targetDesc.isNotBlank()) {
                rect = TutorialAccessibilityService.findNodeByDescription(targetDesc)
            }
            if (rect != null) {
                val adjustedTop = rect.top - statusBarH
                val adjustedBottom = rect.bottom - statusBarH
                visualOverlay?.updateTargetRect(rect.left, adjustedTop, rect.right, adjustedBottom)
                handler.postDelayed({
                    scheduleFindAttempt(targetText, targetDesc, 0, generation)
                }, 200)
            } else {
                visualOverlay?.clearTargetRect()
                scheduleFindAttempt(targetText, targetDesc, attempt + 1, generation)
            }
        }, delay)
    }

    private fun addNavButton() {
        navButtonView = NavButtonView(this) {
            visualOverlay?.advanceStep()
        }
        val dp = resources.displayMetrics.density
        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            else
                WindowManager.LayoutParams.TYPE_PHONE,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL,
            PixelFormat.TRANSLUCENT
        )
        params.gravity = Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL
        params.y = (24 * dp).toInt()
        windowManager!!.addView(navButtonView, params)
    }

    private fun addCloseButton() {
        closeButtonView = CloseButtonView(this)
        closeButtonView!!.onClick = {
            stopSelf()
        }
        val dp = resources.displayMetrics.density
        val params = WindowManager.LayoutParams(
            (36 * dp).toInt(),
            (36 * dp).toInt(),
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            else
                WindowManager.LayoutParams.TYPE_PHONE,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL,
            PixelFormat.TRANSLUCENT
        )
        params.gravity = Gravity.TOP or Gravity.START
        params.x = (8 * dp).toInt()
        params.y = (8 * dp).toInt()
        windowManager!!.addView(closeButtonView, params)
    }

    override fun onDestroy() {
        visualOverlay?.let { windowManager?.removeView(it) }
        navButtonView?.let { windowManager?.removeView(it) }
        closeButtonView?.let { windowManager?.removeView(it) }
        visualOverlay = null
        navButtonView = null
        closeButtonView = null
        instance = null
        super.onDestroy()
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID, "教程引导", NotificationManager.IMPORTANCE_LOW
            )
            val manager = getSystemService(NotificationManager::class.java)
            manager.createNotificationChannel(channel)
        }
    }
}

class VisualOverlayView(
    context: Context,
    stepsJson: String,
    screenW: Int,
    screenH: Int
) : View(context) {

    var onStepChanged: ((stepIndex: Int, stepTotal: Int) -> Unit)? = null
    var onAllStepsDone: (() -> Unit)? = null
    var onFindRequested: ((String, String) -> Unit)? = null

    private val borderPaint = Paint().apply {
        color = Color.parseColor("#FF42A5F5"); style = Paint.Style.STROKE
        strokeWidth = 4f; isAntiAlias = true
        pathEffect = DashPathEffect(floatArrayOf(12f, 8f), 0f)
    }
    private val bubbleBg = Paint().apply {
        color = Color.parseColor("#F5101028"); style = Paint.Style.FILL; isAntiAlias = true
        setShadowLayer(40f, 0f, 8f, Color.parseColor("#CC000000"))
    }
    private val bubbleBorder = Paint().apply {
        color = Color.parseColor("#FFA78BFA"); style = Paint.Style.STROKE
        strokeWidth = 4f; isAntiAlias = true
        setShadowLayer(24f, 0f, 0f, Color.parseColor("#CCA78BFA"))
    }
    private val bubbleBorderOuter = Paint().apply {
        style = Paint.Style.STROKE; strokeWidth = 8f; isAntiAlias = true
    }
    private val bubbleText = Paint().apply {
        color = Color.WHITE; isAntiAlias = true
        textAlign = Align.LEFT; typeface = Typeface.DEFAULT_BOLD
        setShadowLayer(8f, 0f, 3f, Color.parseColor("#CC000000"))
    }
    private val bubbleStepText = Paint().apply {
        color = Color.parseColor("#FFC4B5FD"); isAntiAlias = true
        textAlign = Align.LEFT; typeface = Typeface.DEFAULT_BOLD
        setShadowLayer(4f, 0f, 1f, Color.parseColor("#80000000"))
    }
    private val stepBadgeBg = Paint().apply {
        color = Color.parseColor("#FF667EEA"); style = Paint.Style.FILL; isAntiAlias = true
        setShadowLayer(12f, 0f, 3f, Color.parseColor("#80667EEA"))
    }
    private val stepBadgeText = Paint().apply {
        color = Color.WHITE; textSize = 24f; isAntiAlias = true
        textAlign = Align.CENTER; typeface = Typeface.DEFAULT_BOLD
    }
    private val foundBorderPaint = Paint().apply {
        color = Color.parseColor("#FF00E676"); style = Paint.Style.STROKE
        strokeWidth = 10f; isAntiAlias = true
        setShadowLayer(20f, 0f, 0f, Color.parseColor("#8000E676"))
    }
    private val foundGlowPaint = Paint().apply {
        color = Color.parseColor("#3000E676"); style = Paint.Style.STROKE
        strokeWidth = 20f; isAntiAlias = true
    }
    private val doneBg = Paint().apply {
        color = Color.parseColor("#E612122A"); style = Paint.Style.FILL; isAntiAlias = true
        setShadowLayer(24f, 0f, 4f, Color.parseColor("#80000000"))
    }
    private val doneBorder = Paint().apply {
        color = Color.parseColor("#FF10B981"); style = Paint.Style.STROKE
        strokeWidth = 3f; isAntiAlias = true
        setShadowLayer(16f, 0f, 0f, Color.parseColor("#8010B981"))
    }
    private val doneTxt = Paint().apply {
        color = Color.parseColor("#10B981"); textSize = 26f; isAntiAlias = true
        textAlign = Align.CENTER; typeface = Typeface.DEFAULT_BOLD
        setShadowLayer(8f, 0f, 2f, Color.parseColor("#8010B981"))
    }
    private val pulseAnimator = ValueAnimator.ofFloat(0f, 1f).apply {
        duration = 1500; repeatMode = ValueAnimator.REVERSE; repeatCount = ValueAnimator.INFINITE
        interpolator = DecelerateInterpolator()
        start()
    }
    private var pulseValue = 1f

    private var steps = mutableListOf<Map<String, Any>>()
    private var currentIndex = 0
    private val screenWidth = screenW
    private val screenHeight = screenH
    private var targetRect = RectF()
    private var showComplete = false
    private var hasValidTarget = false
    val isValidTarget: Boolean get() = hasValidTarget
    private var lastFoundCenterY = -1f
    private var prevFoundCenterY = -1f
    var searchGeneration = 0

    init {
        parseSteps(stepsJson)
        pulseAnimator.addUpdateListener { pulseValue = it.animatedValue as Float; invalidate() }
    }

    private fun parseSteps(json: String) {
        try {
            val arr = JSONArray(json)
            for (i in 0 until arr.length()) {
                val obj = arr.getJSONObject(i)
                val rect = obj.getJSONObject("rect")
                steps.add(mapOf(
                    "instruction" to obj.getString("instruction"),
                    "target_text" to obj.optString("target_text", ""),
                    "target_description" to obj.optString("target_description", ""),
                    "left" to rect.getDouble("left"),
                    "top" to rect.getDouble("top"),
                    "width" to rect.getDouble("width"),
                    "height" to rect.getDouble("height"),
                    "bubble_dir" to obj.optString("bubble_dir", "bottom")
                ))
            }
        } catch (_: Exception) {}
    }

    fun currentTargetText(): String =
        if (currentIndex < steps.size) steps[currentIndex]["target_text"] as? String ?: "" else ""
    fun currentTargetDesc(): String =
        if (currentIndex < steps.size) steps[currentIndex]["target_description"] as? String ?: "" else ""

    fun advanceStep() {
        if (showComplete) { onAllStepsDone?.invoke(); return }
        currentIndex++; hasValidTarget = false; lastFoundCenterY = -1f; prevFoundCenterY = -1f
        searchGeneration++
        if (currentIndex >= steps.size) {
            showComplete = true; invalidate(); onAllStepsDone?.invoke(); return
        }
        android.util.Log.d("A11y", "advanceStep: currentIndex=$currentIndex, target='${currentTargetText()}'")
        onStepChanged?.invoke(currentIndex + 1, steps.size); invalidate()
        handler.postDelayed({
            onFindRequested?.invoke(currentTargetText(), currentTargetDesc())
        }, 100)
    }

    fun advanceStepExternally() {
        if (showComplete) { onAllStepsDone?.invoke(); return }
        currentIndex++; hasValidTarget = false; lastFoundCenterY = -1f; prevFoundCenterY = -1f
        searchGeneration++
        if (currentIndex >= steps.size) {
            showComplete = true; invalidate(); onAllStepsDone?.invoke(); return
        }
        android.util.Log.d("A11y", "advanceStepExternally: currentIndex=$currentIndex, target='${currentTargetText()}'")
        onStepChanged?.invoke(currentIndex + 1, steps.size); invalidate()
        handler.postDelayed({
            onFindRequested?.invoke(currentTargetText(), currentTargetDesc())
        }, 100)
    }

    fun updateTargetRect(left: Int, top: Int, right: Int, bottom: Int) {
        hasValidTarget = true
        targetRect = RectF(left.toFloat(), top.toFloat(), right.toFloat(), bottom.toFloat())
        val centerY = (top + bottom) / 2f
        if (lastFoundCenterY > 0 && kotlin.math.abs(centerY - lastFoundCenterY) > 10f) {
            prevFoundCenterY = lastFoundCenterY
        }
        lastFoundCenterY = centerY
        invalidate()
    }

    fun clearTargetRect() {
        hasValidTarget = false
        invalidate()
    }

    fun doFind() {
        val txt = currentTargetText()
        val desc = currentTargetDesc()
        onFindRequested?.invoke(txt, desc)
    }

    override fun onDraw(canvas: Canvas) {
        super.onDraw(canvas)
        if (showComplete) {
            val dp = resources.displayMetrics.density
            val cw = screenWidth * 0.75f; val ch = 110f * dp
            val left = (screenWidth - cw) / 2f; val top = (screenHeight - ch) / 2f
            val rx = 20f * dp
            doneTxt.textSize = 32f * dp
            canvas.drawRoundRect(RectF(left, top, left + cw, top + ch), rx, rx, doneBg)
            canvas.drawRoundRect(RectF(left, top, left + cw, top + ch), rx, rx, doneBorder)
            canvas.drawText("教程完成", screenWidth / 2f, top + ch / 2f + 10f * dp, doneTxt)
            return
        }
        if (steps.isEmpty() || currentIndex >= steps.size) return

        val step = steps[currentIndex]
        val dp = resources.displayMetrics.density
        val instruction = step["instruction"] as? String ?: ""
        val padding = 20f * dp
        val maxW = screenWidth - 24f * dp
        bubbleText.textSize = 22f * dp
        val lines = wrapText(instruction, bubbleText, maxW - padding * 2f)
        val lh = bubbleText.fontSpacing * 1.2f
        val bw = padding * 2f + (lines.maxOfOrNull { bubbleText.measureText(it) } ?: 200f)
        val bh = padding * 2f + lines.size * lh
        val bx = (screenWidth - bw) / 2f
        val by = 48f * dp
        val stepLabel = "步骤 ${currentIndex + 1}/${steps.size}"
        bubbleStepText.textSize = 15f * dp
        val labelH = kotlin.math.abs(bubbleStepText.fontMetrics.ascent)
        val totalH = bh + labelH + 6f * dp
        val rx = 18f * dp

        bubbleBorderOuter.color = Color.argb((96 + (96 * pulseValue)).toInt(), 0xA7, 0x8B, 0xFA)
        val outInset = 6f * dp + 4f * dp * pulseValue
        canvas.drawRoundRect(RectF(bx - outInset, by - outInset, bx + bw + outInset, by + totalH + outInset), rx + outInset, rx + outInset, bubbleBorderOuter)
        canvas.drawRoundRect(RectF(bx, by, bx + bw, by + totalH), rx, rx, bubbleBg)
        canvas.drawRoundRect(RectF(bx, by, bx + bw, by + totalH), rx, rx, bubbleBorder)
        canvas.drawText(stepLabel, bx + padding, by + padding + labelH, bubbleStepText)
        for ((i, line) in lines.withIndex()) {
            canvas.drawText(line, bx + padding, by + padding + labelH + 6f * dp + labelH + i * lh, bubbleText)
        }

        if (hasValidTarget) {
            val r = targetRect
            val glowInset = 12f + pulseValue * 6f
            canvas.drawRoundRect(RectF(r.left - glowInset, r.top - glowInset, r.right + glowInset, r.bottom + glowInset), 16f, 16f, foundGlowPaint)
            val inset = 8f
            canvas.drawRoundRect(RectF(r.left - inset, r.top - inset, r.right + inset, r.bottom + inset), 16f, 16f, foundBorderPaint)
            val bs = 44f * dp
            canvas.drawCircle(r.right - bs / 4f, r.top - bs / 4f, bs / 2f, stepBadgeBg)
            canvas.drawText("${currentIndex + 1}", r.right - bs / 4f, r.top - bs / 4f + 10f * dp, stepBadgeText)
        } else {
            val targetText = step["target_text"] as? String ?: ""
            val targetDesc = step["target_description"] as? String ?: ""
            if (targetText.isBlank() && targetDesc.isNotBlank()) {
                val iconLeft = screenWidth - 160f * dp
                val iconTop = 40f * dp
                val iconRight = screenWidth - 20f * dp
                val iconBottom = 120f * dp
                canvas.drawRoundRect(RectF(iconLeft, iconTop, iconRight, iconBottom), 14f, 14f, foundBorderPaint)
                canvas.drawText("${currentIndex + 1}", iconRight - 18f * dp, iconTop - 8f * dp + 8f * dp, stepBadgeText)
            }
            val isScrollStep = instruction.contains("向下") || instruction.contains("向上") ||
                    instruction.contains("下滑") || instruction.contains("上滑") ||
                    instruction.contains("滑动") || instruction.contains("找到")
            if (isScrollStep) {
                val arrowChar: String
                val arrowLabel: String
                if (prevFoundCenterY > 0 && lastFoundCenterY > 0 && lastFoundCenterY < prevFoundCenterY) {
                    arrowChar = "↑"; arrowLabel = "向上滑动查找"
                } else {
                    arrowChar = "↓"; arrowLabel = "向下滑动查找"
                }
                val arrowAlpha = (128 + (127 * pulseValue)).toInt()
                val arrowSize = 140f * dp
                val labelSize = 18f * dp
                val arrowPaint = Paint().apply {
                    color = Color.argb(arrowAlpha, 0xFF, 0x97, 0x16)
                    textSize = arrowSize; isAntiAlias = true
                    textAlign = Align.CENTER; typeface = Typeface.DEFAULT_BOLD
                    setShadowLayer(30f, 0f, 10f, Color.parseColor("#C0000000"))
                }
                val labelPaint = Paint().apply {
                    color = Color.argb(arrowAlpha, 0xFF, 0x97, 0x16)
                    textSize = labelSize; isAntiAlias = true
                    textAlign = Align.CENTER; typeface = Typeface.DEFAULT_BOLD
                    setShadowLayer(8f, 0f, 3f, Color.parseColor("#C0000000"))
                }
                val arrowY = screenHeight * 0.68f
                canvas.drawText(arrowChar, screenWidth / 2f, arrowY, arrowPaint)
                canvas.drawText(arrowLabel, screenWidth / 2f, arrowY + arrowSize * 0.4f + labelSize, labelPaint)
            }
        }
    }

    private fun wrapText(text: String, paint: Paint, maxWidth: Float): List<String> {
        if (text.isEmpty()) return emptyList()
        val result = mutableListOf<String>()
        var line = StringBuilder()
        for (ch in text) {
            val test = line.toString() + ch
            if (paint.measureText(test) > maxWidth && line.isNotEmpty()) {
                result.add(line.toString()); line = StringBuilder(ch.toString())
            } else line.append(ch)
        }
        if (line.isNotEmpty()) result.add(line.toString())
        return result
    }
}

class CloseButtonView(context: Context) : View(context) {
    var onClick: (() -> Unit)? = null

    private val bgPaint = Paint().apply {
        color = Color.parseColor("#CCFFFFFF"); style = Paint.Style.FILL; isAntiAlias = true
        setShadowLayer(8f, 0f, 2f, Color.parseColor("#40000000"))
    }
    private val xPaint = Paint().apply {
        color = Color.parseColor("#FF666666"); style = Paint.Style.STROKE
        strokeWidth = 3f; isAntiAlias = true; strokeCap = Paint.Cap.ROUND
    }

    init { isClickable = true }

    override fun onDraw(canvas: Canvas) {
        val cx = width / 2f; val cy = height / 2f
        val radius = width * 0.42f
        canvas.drawCircle(cx, cy, radius, bgPaint)
        val inset = radius * 0.35f
        canvas.drawLine(cx - inset, cy - inset, cx + inset, cy + inset, xPaint)
        canvas.drawLine(cx + inset, cy - inset, cx - inset, cy + inset, xPaint)
    }

    override fun performClick(): Boolean {
        super.performClick(); onClick?.invoke(); return true
    }

    override fun onTouchEvent(event: MotionEvent): Boolean {
        if (event.action == MotionEvent.ACTION_DOWN) { performClick(); return true }
        return true
    }
}

class FindButtonView(context: Context, private val onClick: () -> Unit) : View(context) {
    private val bgPaint = Paint().apply {
        color = Color.parseColor("#FF667EEA"); style = Paint.Style.FILL; isAntiAlias = true
        setShadowLayer(8f, 0f, 3f, Color.parseColor("#80667EEA"))
    }
    private val textPaint = Paint().apply {
        color = Color.WHITE; textSize = 18f * context.resources.displayMetrics.density
        isAntiAlias = true; textAlign = Align.CENTER; typeface = Typeface.DEFAULT_BOLD
    }
    init { isClickable = true }

    override fun onMeasure(wms: Int, hms: Int) {
        val dp = resources.displayMetrics.density
        setMeasuredDimension((88 * dp).toInt(), (38 * dp).toInt())
    }
    override fun onDraw(canvas: Canvas) {
        val dp = resources.displayMetrics.density
        canvas.drawRoundRect(0f, 0f, width.toFloat(), height.toFloat(), 19f * dp, 19f * dp, bgPaint)
        canvas.drawText("查找", width / 2f, height / 2f + 6f * dp, textPaint)
    }
    override fun performClick(): Boolean { super.performClick(); onClick(); return true }
    override fun onTouchEvent(event: MotionEvent): Boolean {
        if (event.action == MotionEvent.ACTION_DOWN) { performClick(); return true }
        return true
    }
}

class AgentButtonView(context: Context) : View(context) {
    var onClick: (() -> Unit)? = null

    private val bgPaint = Paint().apply {
        color = Color.parseColor("#FF42A5F5"); style = Paint.Style.FILL; isAntiAlias = true
        setShadowLayer(16f, 0f, 4f, Color.parseColor("#8042A5F5"))
    }
    private val textPaint = Paint().apply {
        color = Color.WHITE; textSize = 28f * context.resources.displayMetrics.density
        isAntiAlias = true; textAlign = Align.CENTER; typeface = Typeface.DEFAULT_BOLD
    }
    private var breathAnimator: ValueAnimator? = null
    private var breathAlpha = 1f

    init { isClickable = true }

    fun startBreathing() {
        breathAnimator = ValueAnimator.ofFloat(1f, 0.55f).apply {
            duration = 1200; repeatMode = ValueAnimator.REVERSE; repeatCount = ValueAnimator.INFINITE
            interpolator = DecelerateInterpolator()
            addUpdateListener { breathAlpha = it.animatedValue as Float; invalidate() }
            start()
        }
    }

    fun stopBreathing() {
        breathAnimator?.cancel(); breathAnimator = null
        breathAlpha = 1f
    }

    override fun onDraw(canvas: Canvas) {
        val cx = width / 2f; val cy = height / 2f
        val radius = width * 0.46f
        val ringPaint = Paint().apply {
            style = Paint.Style.STROKE; strokeWidth = 3f; isAntiAlias = true
            color = Color.argb((255 * breathAlpha).toInt(), 0x42, 0xA5, 0xF5)
        }
        canvas.drawCircle(cx, cy, radius, bgPaint)
        canvas.drawCircle(cx, cy, radius + 6f, ringPaint)
        val dp = resources.displayMetrics.density
        canvas.drawText("a", cx, cy + 10f * dp, textPaint)
    }

    override fun performClick(): Boolean {
        super.performClick(); onClick?.invoke(); return true
    }

    override fun onTouchEvent(event: MotionEvent): Boolean {
        if (event.action == MotionEvent.ACTION_DOWN) { performClick(); return true }
        return true
    }
}

class NavButtonView(context: Context, private val onClick: () -> Unit) : View(context) {
    private val paint = Paint().apply {
        color = Color.parseColor("#F0667EEA"); style = Paint.Style.FILL; isAntiAlias = true
    }
    private val textPaint = Paint().apply {
        color = Color.WHITE; textSize = 18f * context.resources.displayMetrics.density
        isAntiAlias = true; textAlign = Align.CENTER; typeface = Typeface.DEFAULT_BOLD
    }
    private var label = "下一步"
    init { isClickable = true }
    fun updateState(stepIndex: Int, stepTotal: Int) {
        label = if (stepIndex >= stepTotal) "完成" else "下一步"
        requestLayout(); invalidate()
    }
    override fun onMeasure(wms: Int, hms: Int) {
        val dp = resources.displayMetrics.density
        val tw = textPaint.measureText(label) + (48 * dp)
        setMeasuredDimension(tw.toInt(), (38 * dp).toInt())
    }
    override fun onDraw(canvas: Canvas) {
        val dp = resources.displayMetrics.density
        val rx = 19f * dp
        canvas.drawRoundRect(0f, 0f, width.toFloat(), height.toFloat(), rx, rx, paint)
        canvas.drawText(label, width / 2f, height / 2f + 6f * dp, textPaint)
    }
    override fun performClick(): Boolean { super.performClick(); onClick(); return true }
    override fun onTouchEvent(event: MotionEvent): Boolean {
        if (event.action == MotionEvent.ACTION_DOWN) { performClick(); return true }; return true
    }
}
