// GENERATED CODE - DO NOT MODIFY BY HAND
//
// This is a placeholder Glance (Jetpack Compose) widget.
package com.vertex.cortex

import androidx.compose.runtime.Composable
import android.content.Context
import androidx.compose.ui.graphics.Color
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.provideContent
import androidx.glance.background
import androidx.glance.currentState
import androidx.glance.layout.Box
import androidx.glance.layout.fillMaxSize
import androidx.glance.text.Text
import es.antonborri.home_widget.HomeWidgetGlanceState
import es.antonborri.home_widget.HomeWidgetGlanceStateDefinition
import es.antonborri.home_widget.HomeWidgetPlugin
import androidx.glance.layout.Column
import androidx.glance.layout.Row
import androidx.glance.layout.fillMaxWidth
import androidx.glance.layout.size
import androidx.glance.LocalSize
import androidx.glance.appwidget.SizeMode
import androidx.glance.layout.Alignment
import androidx.glance.layout.Spacer
import androidx.glance.layout.fillMaxHeight
import androidx.glance.text.TextStyle
import androidx.glance.color.ColorProvider
import androidx.compose.ui.unit.sp
import androidx.glance.text.FontWeight
import androidx.glance.layout.height
import androidx.compose.ui.unit.dp
import androidx.glance.layout.padding
import androidx.glance.appwidget.cornerRadius
import androidx.core.os.ConfigurationCompat
import java.util.Locale
import androidx.glance.GlanceTheme
import androidx.glance.action.clickable
import android.net.Uri
import es.antonborri.home_widget.actionStartActivity

class CortexTasksSchemaHomeWidget : GlanceAppWidget() {
  override val sizeMode = SizeMode.Exact
  override val stateDefinition = HomeWidgetGlanceStateDefinition()

  override suspend fun provideGlance(context: Context, id: GlanceId) {
    provideContent { WidgetContent(context, currentState()) }
  }

  override suspend fun providePreview(context: Context, widgetCategory: Int) {
    provideContent { WidgetContent(context, HomeWidgetGlanceState(HomeWidgetPlugin.getData(context))) }
  }

  fun previewFingerprint(context: Context): String {
    val hwLocales = hwCurrentLocales(context)
    val hwPreviewData =
        CortexTasksSchemaData.fromPreferences(HomeWidgetPlugin.getData(context))
    return listOf(
      "a34faa8e",
      hwLocales.joinToString(","),
      hwPreviewData.toString(),
    ).joinToString("|")
  }

  @Composable
  private fun WidgetContent(context: Context, currentState: HomeWidgetGlanceState) {
    val prefs = currentState.preferences
    val widgetData = CortexTasksSchemaData.fromPreferences(prefs)
    val compact = LocalSize.current.height < 104.dp
    val wide = LocalSize.current.width >= 195.dp
    val accent = ColorProvider(day = Color(0xFF3366E8), night = Color(0xFF91A9FF))
    val surface = ColorProvider(day = Color(0xFFFFFFFF), night = Color(0xFF101116))
    val pill = ColorProvider(day = Color(0xFFF3F5F9), night = Color(0xFF1B1E26))
    val ink = ColorProvider(day = Color(0xFF171A21), night = Color(0xFFF2F3F7))
    val muted = ColorProvider(day = Color(0xFF737985), night = Color(0xFFADB3C0))
    val open = actionStartActivity<MainActivity>(context, Uri.parse("cortex://tasks?homeWidget"))
    val add = actionStartActivity<MainActivity>(context, Uri.parse("cortex://tasks/add?homeWidget"))
    Box(GlanceModifier.fillMaxSize().background(ColorProvider(day = Color(0xFFE2E5EC), night = Color(0xFF30333D))).cornerRadius(22.dp).padding(1.dp)) {
        Column(GlanceModifier.fillMaxSize().background(surface).cornerRadius(21.dp).padding(if (compact) 6.dp else 12.dp),
            verticalAlignment = Alignment.CenterVertically) {
            if (!compact) {
                Text(if (wide) "CORTEX  ·  " + widgetData.widgetTitle.orEmpty() else widgetData.widgetTitle.orEmpty(),
                    modifier = GlanceModifier.fillMaxWidth().clickable(open), maxLines = 1,
                    style = TextStyle(color = accent, fontSize = 11.sp, fontWeight = FontWeight.Bold))
                Spacer(GlanceModifier.height(6.dp))
            }
            Row(GlanceModifier.fillMaxWidth().background(pill).cornerRadius(16.dp),
                verticalAlignment = Alignment.CenterVertically) {
                Column(GlanceModifier.defaultWeight().clickable(open).padding(start = 10.dp, top = 6.dp, bottom = 6.dp, end = 2.dp)) {
                    Text(widgetData.nextTask.orEmpty(), maxLines = if (LocalSize.current.height >= 140.dp) 2 else 1,
                        style = TextStyle(color = ink, fontSize = 14.sp, fontWeight = FontWeight.Bold))
                    if (LocalSize.current.height >= 64.dp) {
                        Text(widgetData.taskCount.orEmpty(), maxLines = 1, style = TextStyle(color = muted, fontSize = 11.sp))
                    }
                }
                Box(GlanceModifier.size(44.dp).clickable(add), contentAlignment = Alignment.Center) {
                    Text("+", style = TextStyle(color = accent, fontSize = 24.sp, fontWeight = FontWeight.Bold))
                }
            }
        }
    }
  }
}

data class CortexTasksSchemaData(
    val widgetTitle: String? = null,
    val nextTask: String? = null,
    val taskCount: String? = null,
) {
    companion object {
        private const val PREFERENCES_PREFIX = "home_widget.CortexTasksSchema"

        fun fromPreferences(prefs: android.content.SharedPreferences): CortexTasksSchemaData {
            return CortexTasksSchemaData(
                widgetTitle = prefs.getString("${PREFERENCES_PREFIX}.widgetTitle", "Tasks"),
                nextTask = prefs.getString("${PREFERENCES_PREFIX}.nextTask", "Nothing on your list yet"),
                taskCount = prefs.getString("${PREFERENCES_PREFIX}.taskCount", "Tap to add a task"),
            )
        }
    }
}


private fun hwCurrentLocales(context: Context): List<String> {
    val configured = ConfigurationCompat
        .getLocales(context.resources.configuration)
    val tags = mutableListOf<String>()
    for (index in 0 until configured.size()) {
        val locale = configured[index] ?: continue
        val tag = locale.toLanguageTag()
        if (tag.isNotEmpty() && tag != "und") tags.add(tag)
    }
    if (tags.isEmpty()) {
        val fallback = Locale.getDefault().toLanguageTag()
        if (fallback.isNotEmpty() && fallback != "und") tags.add(fallback)
    }
    return tags
}
