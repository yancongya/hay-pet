# Flutter Feature Contract: Insights

## Scope

Rebuild the Flutter insights tab with BeeCount-style analytics hierarchy while preserving Hay!Pet Web record semantics.

In scope:

- Weight, expense, and event insight tabs.
- Month, quarter, year, and all-time scope controls.
- Period navigation and latest-period reset.
- Per-tab summary metrics, compact trend view, and primary breakdown/ranking.
- Event check-in summary under the event tab.
- Share/report entry as a top-level action, even if poster generation remains phased.

Out of scope for the first Flutter pass:

- Full annual report carousel.
- Deep heatmaps and every Web advanced analysis card.
- AI-generated health advice.
- Copying Web chart layouts or ECharts behavior directly.

## Web References

- `frontend/src/views/InsightsView.vue`
- `frontend/src/components/common/TimeScopeSelector.vue`
- `frontend/src/components/insights/WeightTrendCard.vue`
- `frontend/src/components/insights/WeightSafetyRange.vue`
- `frontend/src/components/insights/HabitStats.vue`
- `frontend/src/components/insights/ExpenseComparison.vue`
- `frontend/src/components/insights/EventTypeRanking.vue`
- `frontend/src/components/insights/EventHeatmap.vue`
- `frontend/src/stores/weight.ts`
- `frontend/src/stores/expenses.ts`
- `frontend/src/stores/events.ts`

## BeeCount Flutter References

- `reference/BeeCount/lib/pages/main/analytics_page.dart`
- `reference/BeeCount/lib/widgets/analytics/analytics_summary.dart`
- `reference/BeeCount/lib/widgets/analytics/category_rank_row.dart`
- `reference/BeeCount/lib/widgets/charts/line_chart.dart`
- `reference/BeeCount/lib/widgets/charts/category_pie_chart.dart`
- `reference/BeeCount/lib/providers/statistics_providers.dart`

## Flutter Targets

- `flutter/lib/screens/insights/insights_placeholder.dart`
- `flutter/lib/providers/insights_provider.dart` or `flutter/lib/utils/insights_metrics.dart`
- `flutter/lib/widgets/insights/insight_metric_grid.dart`
- `flutter/lib/widgets/insights/insight_breakdown_list.dart`
- `flutter/lib/widgets/insights/insight_trend_card.dart`
- `flutter/lib/utils/record_date_utils.dart` if period utilities are shared with details.

## UI Contract

Use BeeCount's analytics hierarchy as the layout source:

1. Top area:
   - Keep the app shell header outside the insights content.
   - Inside insights, show a compact control surface.
   - Primary type switch: `体重 / 花费 / 事件`.
   - Period controls: `月 / 季 / 年 / 全部`, current period label, previous/next, and latest reset.
   - Share/report action stays visible but does not dominate the first viewport.
2. Summary:
   - Show compact key metrics before charts.
   - Avoid large Web-style hero cards that consume the first viewport.
3. Main trend:
   - Use one primary chart or trend surface per selected tab.
   - Prefer a simple line/bar trend over multiple stacked charts.
4. Breakdown:
   - Weight: current/latest, highest, lowest, average, change, and trend notes.
   - Expense: total, daily average, transaction count, category count, category ranking.
   - Event: total, type count, top type, frequency, type ranking.
   - Check-in: task count, total check-ins, average streak, completion rate.
5. Secondary analysis:
   - Heatmaps, monthly cross-type trends, top expense list, and advanced anomaly/safety cards should be below the primary flow or deferred.

Do not reproduce the Web mobile issue where type controls, report entry, time controls, and share controls wrap into many rows.

## Data Contract

- Use `unifiedRecordsProvider` for cross-type summaries and recent activity.
- Use `weightStateProvider`, `expenseStateProvider`, and `eventStateProvider` for type-specific data.
- Put derived statistics in a provider or pure utility, not inline in the screen widget.
- The selected period must filter all tab metrics consistently.
- Demo mode uses seeded mock repositories.
- Visitor mode uses local/empty records.
- Real mode uses API-backed repositories according to `docs/flutter/DATA_CONTRACT.md`.

Minimum first-pass metrics:

- Weight: latest/current, max, min, average, first-to-last change, trend points.
- Expense: total, average per day, average per transaction, count, category ranking.
- Event: total count, type ranking, check-in task summary.
- Share stats: four values for the active tab, matching Web `shareStats` semantics.

## Localization Contract

User-facing labels must be Chinese-ready and must not hardcode English picker labels.

Required labels:

- `体重`, `花费`, `事件`
- `月`, `季`, `年`, `全部`
- `最新`, `最高`, `最低`, `平均`
- `总花费`, `日均`, `笔数`, `分类`
- `总次数`, `类型`, `频率`, `打卡`
- `分享`, `报告`

## Validation

Minimum for implementation:

```bash
cd flutter
dart format lib/screens/insights lib/widgets/insights lib/providers lib/utils
flutter analyze lib/screens/insights lib/widgets/insights
git diff --check
```

Preview:

```powershell
scripts/flutter-dev.ps1 -Port 5190 -Mode web-server -Restart
```

## Non-Goals

- Do not copy Vue/ECharts layout directly into Flutter.
- Do not add a separate Web-style page shell inside the existing Flutter shell.
- Do not make every Web analytics card visible in the first Flutter pass.
- Do not calculate statistics separately in each widget when a shared provider can own the contract.
