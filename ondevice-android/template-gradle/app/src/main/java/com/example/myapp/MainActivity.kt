package com.example.myapp

import android.os.Bundle
import android.widget.TextView
import androidx.appcompat.app.AppCompatActivity

class MainActivity : AppCompatActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val features = listOf("AGP", "Kotlin", "androidx")
        val tv = TextView(this).apply {
            text = "Gradle 工程运行中：" + features.joinToString(" + ")
            textSize = 20f
        }
        setContentView(tv)
    }
}
