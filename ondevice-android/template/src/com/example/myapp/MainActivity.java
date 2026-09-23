package com.example.myapp;

import android.app.Activity;
import android.graphics.Color;
import android.os.Bundle;
import android.view.Gravity;
import android.widget.LinearLayout;
import android.widget.TextView;

public class MainActivity extends Activity {
    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        LinearLayout box = new LinearLayout(this);
        box.setOrientation(LinearLayout.VERTICAL);
        box.setGravity(Gravity.CENTER);
        box.setPadding(48, 48, 48, 48);

        TextView title = new TextView(this);
        title.setText("My App");
        title.setTextSize(24);
        title.setGravity(Gravity.CENTER);

        TextView sub = new TextView(this);
        sub.setText("Replace this with your UI.");
        sub.setTextSize(15);
        sub.setGravity(Gravity.CENTER);
        sub.setTextColor(Color.DKGRAY);
        sub.setPadding(0, 24, 0, 0);

        box.addView(title);
        box.addView(sub);
        setContentView(box);
    }
}
