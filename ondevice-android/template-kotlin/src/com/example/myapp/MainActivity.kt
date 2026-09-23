package com.example.myapp

import android.app.Activity
import android.graphics.Color
import android.os.Bundle
import android.view.Gravity
import android.widget.LinearLayout
import android.widget.TextView

class MainActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        val items = listOf("Kotlin", "on-device", "build")

        val box = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(48, 48, 48, 48)
        }

        // Kotlin lambda：验证无 Gradle 流水线下 lambda 可用（Java 需 core-lambda-stubs）
        val title = TextView(this).apply {
            text = items.joinToString(" · ") { it.uppercase() }
            textSize = 24f
            gravity = Gravity.CENTER
        }

        val sub = TextView(this).apply {
            text = "Built with kotlinc -> d8 -> apksigner, no Gradle."
            textSize = 15f
            gravity = Gravity.CENTER
            setTextColor(Color.DKGRAY)
            setPadding(0, 24, 0, 0)
        }

        box.addView(title)
        box.addView(sub)
        setContentView(box)
    }
}
