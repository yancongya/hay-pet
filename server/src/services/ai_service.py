import httpx
import json
from typing import Optional
from sqlalchemy.orm import Session
from ..models.pet import Pet
from ..models.weight import WeightRecord
from ..models.expense import ExpenseRecord
from ..models.event import EventRecord


class AIService:
    def __init__(self, api_key: str, base_url: str, model: str):
        self.api_key = api_key
        self.base_url = base_url
        self.model = model

    async def analyze_pet_health(
        self, pet: Pet, weights: list, expenses: list, events: list
    ) -> dict:
        """Analyze pet health data using LLM"""

        # Prepare context
        context = self._build_context(pet, weights, expenses, events)

        # Call LLM
        prompt = f"""你是一个宠物健康分析专家。根据以下宠物数据，提供健康分析和建议。

{context}

请用 JSON 格式返回分析结果，包含以下字段：
{{
  "health_score": 0-100的健康评分,
  "weight_trend": "increasing/decreasing/stable",
  "weight_concern": "体重相关的担忧或null",
  "expense_analysis": "花费分析",
  "upcoming_events": "即将到期的事件",
  "recommendations": ["建议1", "建议2", ...],
  "alerts": ["警告1", "警告2", ...]
}}"""

        try:
            async with httpx.AsyncClient() as client:
                response = await client.post(
                    f"{self.base_url}/chat/completions",
                    headers={
                        "Authorization": f"Bearer {self.api_key}",
                        "Content-Type": "application/json",
                    },
                    json={
                        "model": self.model,
                        "messages": [
                            {
                                "role": "system",
                                "content": "你是一个专业的宠物健康分析助手。",
                            },
                            {"role": "user", "content": prompt},
                        ],
                        "temperature": 0.7,
                        "max_tokens": 1000,
                    },
                    timeout=30.0,
                )

                if response.status_code == 200:
                    data = response.json()
                    content = data["choices"][0]["message"]["content"]
                    # Try to parse JSON from response
                    try:
                        # Handle markdown code blocks
                        if "```json" in content:
                            content = content.split("```json")[1].split("```")[0]
                        elif "```" in content:
                            content = content.split("```")[1].split("```")[0]
                        return json.loads(content.strip())
                    except json.JSONDecodeError:
                        return {
                            "health_score": 75,
                            "weight_trend": "stable",
                            "weight_concern": None,
                            "expense_analysis": "数据正常",
                            "upcoming_events": "无",
                            "recommendations": ["继续保持良好的喂养习惯"],
                            "alerts": [],
                        }
                else:
                    return self._fallback_analysis(pet, weights, expenses, events)
        except Exception as e:
            return self._fallback_analysis(pet, weights, expenses, events)

    def _build_context(
        self, pet: Pet, weights: list, expenses: list, events: list
    ) -> str:
        """Build context string from pet data"""
        lines = [
            f"宠物名称: {pet.name}",
            f"类型: {pet.type}",
            f"品种: {pet.species or '未知'}",
        ]

        if weights:
            lines.append(f"\n体重记录 (最近{len(weights)}条):")
            for w in weights[-5:]:
                lines.append(f"  - {w.date}: {w.weight}{w.unit}")

        if expenses:
            lines.append(f"\n花费记录 (最近{len(expenses)}条):")
            for e in expenses[-5:]:
                lines.append(f"  - {e.date}: {e.category} ¥{e.amount}")

        if events:
            lines.append(f"\n事件记录 (最近{len(events)}条):")
            for e in events[-5:]:
                lines.append(f"  - {e.date}: {e.description}")

        return "\n".join(lines)

    def _fallback_analysis(
        self, pet: Pet, weights: list, expenses: list, events: list
    ) -> dict:
        """Fallback analysis when LLM is unavailable"""
        # Simple rule-based analysis
        health_score = 80
        weight_trend = "stable"
        weight_concern = None
        alerts = []
        recommendations = []

        if weights and len(weights) >= 2:
            recent = weights[-1].weight
            previous = weights[-2].weight
            change = (recent - previous) / previous * 100

            if change > 10:
                weight_trend = "increasing"
                weight_concern = f"体重增长 {change:.1f}%，建议控制饮食"
                health_score -= 10
                alerts.append("体重增长过快")
            elif change < -10:
                weight_trend = "decreasing"
                weight_concern = f"体重下降 {abs(change):.1f}%，请关注健康"
                health_score -= 15
                alerts.append("体重下降明显")

        if not recommendations:
            recommendations = ["定期记录体重", "保持规律喂养", "定期体检"]

        return {
            "health_score": health_score,
            "weight_trend": weight_trend,
            "weight_concern": weight_concern,
            "expense_analysis": "数据正常",
            "upcoming_events": "无",
            "recommendations": recommendations,
            "alerts": alerts,
        }
