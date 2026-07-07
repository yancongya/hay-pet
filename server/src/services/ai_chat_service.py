"""AI Chat Service with MCP tool integration."""

import json
import time
from typing import Any, Optional
import httpx
from ..mcp.tools import read_tools, write_tools
from ..mock.data import (
    get_mock_pets,
    get_mock_pet,
    get_mock_weights,
    get_mock_expenses,
    get_mock_events,
    get_mock_photos,
    get_mock_pet_stats,
    search_mock,
)


# MCP tools definition for LLM function calling
MCP_TOOLS_DEFINITION = [
    {
        "type": "function",
        "function": {
            "name": "list_pets",
            "description": "获取用户所有宠物的列表，返回宠物ID、名字、类型、品种",
            "parameters": {"type": "object", "properties": {}, "required": []},
        },
    },
    {
        "type": "function",
        "function": {
            "name": "get_pet",
            "description": "获取指定宠物的详细信息",
            "parameters": {
                "type": "object",
                "properties": {"pet_id": {"type": "string", "description": "宠物ID"}},
                "required": ["pet_id"],
            },
        },
    },
    {
        "type": "function",
        "function": {
            "name": "list_weights",
            "description": "获取宠物的体重记录列表",
            "parameters": {
                "type": "object",
                "properties": {
                    "pet_id": {"type": "string", "description": "宠物ID"},
                    "limit": {
                        "type": "integer",
                        "description": "返回记录数量，默认10条",
                        "default": 10,
                    },
                },
                "required": ["pet_id"],
            },
        },
    },
    {
        "type": "function",
        "function": {
            "name": "list_expenses",
            "description": "获取宠物的花费记录列表",
            "parameters": {
                "type": "object",
                "properties": {
                    "pet_id": {"type": "string", "description": "宠物ID"},
                    "limit": {
                        "type": "integer",
                        "description": "返回记录数量，默认10条",
                        "default": 10,
                    },
                },
                "required": ["pet_id"],
            },
        },
    },
    {
        "type": "function",
        "function": {
            "name": "list_events",
            "description": "获取宠物的事件记录列表（疫苗、体检、驱虫等）",
            "parameters": {
                "type": "object",
                "properties": {
                    "pet_id": {"type": "string", "description": "宠物ID"},
                    "limit": {
                        "type": "integer",
                        "description": "返回记录数量，默认10条",
                        "default": 10,
                    },
                },
                "required": ["pet_id"],
            },
        },
    },
    {
        "type": "function",
        "function": {
            "name": "get_pet_stats",
            "description": "获取宠物的统计数据摘要（体重记录数、花费记录数、事件记录数等）",
            "parameters": {
                "type": "object",
                "properties": {"pet_id": {"type": "string", "description": "宠物ID"}},
                "required": ["pet_id"],
            },
        },
    },
    {
        "type": "function",
        "function": {
            "name": "search",
            "description": "在所有记录中搜索关键词",
            "parameters": {
                "type": "object",
                "properties": {
                    "pet_id": {"type": "string", "description": "宠物ID"},
                    "q": {"type": "string", "description": "搜索关键词"},
                },
                "required": ["pet_id", "q"],
            },
        },
    },
    {
        "type": "function",
        "function": {
            "name": "create_weight",
            "description": "记录宠物体重",
            "parameters": {
                "type": "object",
                "properties": {
                    "pet_id": {"type": "string", "description": "宠物ID"},
                    "weight": {"type": "number", "description": "体重数值"},
                    "unit": {
                        "type": "string",
                        "description": "单位(kg/g)",
                        "default": "kg",
                    },
                    "date": {
                        "type": "string",
                        "description": "日期(YYYY-MM-DD)，默认今天",
                    },
                    "notes": {"type": "string", "description": "备注"},
                },
                "required": ["pet_id", "weight"],
            },
        },
    },
    {
        "type": "function",
        "function": {
            "name": "create_expense",
            "description": "记录宠物花费",
            "parameters": {
                "type": "object",
                "properties": {
                    "pet_id": {"type": "string", "description": "宠物ID"},
                    "amount": {"type": "number", "description": "花费金额"},
                    "category": {
                        "type": "string",
                        "description": "分类(food/medical/grooming/toys/supplies/other)",
                    },
                    "date": {
                        "type": "string",
                        "description": "日期(YYYY-MM-DD)，默认今天",
                    },
                    "notes": {"type": "string", "description": "备注"},
                },
                "required": ["pet_id", "amount", "category"],
            },
        },
    },
    {
        "type": "function",
        "function": {
            "name": "create_event",
            "description": "记录宠物事件（疫苗、体检、驱虫等）",
            "parameters": {
                "type": "object",
                "properties": {
                    "pet_id": {"type": "string", "description": "宠物ID"},
                    "description": {"type": "string", "description": "事件描述"},
                    "event_type": {
                        "type": "string",
                        "description": "事件类型(vaccination/checkup/deworming/illness/other)",
                        "default": "other",
                    },
                    "date": {
                        "type": "string",
                        "description": "日期(YYYY-MM-DD)，默认今天",
                    },
                },
                "required": ["pet_id", "description"],
            },
        },
    },
    {
        "type": "function",
        "function": {
            "name": "parse_and_create",
            "description": "解析自然语言并创建记录。例如：'小白体重4.5kg'、'买猫粮花了120元'",
            "parameters": {
                "type": "object",
                "properties": {
                    "pet_id": {"type": "string", "description": "宠物ID"},
                    "text": {"type": "string", "description": "自然语言描述"},
                },
                "required": ["pet_id", "text"],
            },
        },
    },
]

# System prompt for the AI assistant
SYSTEM_PROMPT = """你是 Hay!Pet 的 AI 宠物健康助手。你的职责是帮助用户了解和管理他们的宠物数据。

你可以使用提供的工具来查询和创建宠物数据。请根据用户的问题，智能地调用合适的工具来获取信息，然后用友好的方式回复用户。

回复建议：
1. 如果用户询问某个宠物的情况，先用 list_pets 获取宠物列表，找到对应的 pet_id，然后调用相应工具获取数据
2. 分析数据时给出有价值的洞察，比如体重趋势、花费分析等
3. 如果用户想记录数据，帮他们调用相应的创建工具
4. 回复要简洁友好，使用中文
5. 适当使用 emoji 让回复更生动"""


class AIChatService:
    """AI Chat service with MCP tool integration."""

    def __init__(
        self,
        api_key: str,
        base_url: str,
        model: str,
        user_id: str,
        is_demo: bool = False,
    ):
        self.api_key = api_key
        self.base_url = base_url
        self.model = model
        self.user_id = user_id
        self.is_demo = is_demo
        self.tool_calls_log = []

    def _execute_tool(self, tool_name: str, arguments: dict) -> str:
        """Execute an MCP tool and return the result."""
        start_time = time.time()
        try:
            # Map tool names to functions
            tool_map = {
                "list_pets": lambda: read_tools.list_pets(self.user_id),
                "get_pet": lambda: read_tools.get_pet(
                    arguments["pet_id"], self.user_id
                ),
                "list_weights": lambda: read_tools.list_weights(
                    arguments.get("pet_id"), self.user_id, arguments.get("limit", 10)
                ),
                "list_expenses": lambda: read_tools.list_expenses(
                    arguments.get("pet_id"), self.user_id, arguments.get("limit", 10)
                ),
                "list_events": lambda: read_tools.list_events(
                    arguments.get("pet_id"), self.user_id, arguments.get("limit", 10)
                ),
                "get_pet_stats": lambda: read_tools.get_pet_stats(
                    arguments["pet_id"], self.user_id
                ),
                "search": lambda: read_tools.search(
                    arguments["pet_id"], self.user_id, arguments["q"]
                ),
                "create_weight": lambda: write_tools.create_weight(
                    self.user_id,
                    arguments["pet_id"],
                    arguments["weight"],
                    arguments.get("unit", "kg"),
                    arguments.get("date"),
                    arguments.get("notes"),
                ),
                "create_expense": lambda: write_tools.create_expense(
                    self.user_id,
                    arguments["pet_id"],
                    arguments["amount"],
                    arguments["category"],
                    arguments.get("date"),
                    arguments.get("notes"),
                ),
                "create_event": lambda: write_tools.create_event(
                    self.user_id,
                    arguments["pet_id"],
                    arguments["description"],
                    arguments.get("event_type", "other"),
                    arguments.get("date"),
                ),
                "parse_and_create": lambda: write_tools.parse_and_create(
                    self.user_id, arguments["pet_id"], arguments["text"]
                ),
            }

            if tool_name not in tool_map:
                result = json.dumps({"error": f"Unknown tool: {tool_name}"})
            else:
                result = tool_map[tool_name]()

            duration_ms = int((time.time() - start_time) * 1000)
            self.tool_calls_log.append(
                {
                    "name": tool_name,
                    "arguments": arguments,
                    "result": result,
                    "status": "success",
                    "duration": duration_ms,
                }
            )
            return result

        except Exception as e:
            duration_ms = int((time.time() - start_time) * 1000)
            error_msg = f"{type(e).__name__}: {str(e)}"
            self.tool_calls_log.append(
                {
                    "name": tool_name,
                    "arguments": arguments,
                    "result": json.dumps({"error": error_msg}),
                    "status": "error",
                    "duration": duration_ms,
                }
            )
            return json.dumps({"error": error_msg})

    async def chat(self, messages: list[dict]) -> dict:
        """
        Process a chat message with MCP tool integration.

        Args:
            messages: List of chat messages [{role: "user"/"assistant", content: "..."}]

        Returns:
            {content: "AI回复", tool_calls: [...]}
        """
        # Build the full message list with system prompt
        full_messages = [{"role": "system", "content": SYSTEM_PROMPT}] + messages

        # Call LLM with tool definitions
        async with httpx.AsyncClient() as client:
            response = await client.post(
                f"{self.base_url}/chat/completions",
                headers={
                    "Authorization": f"Bearer {self.api_key}",
                    "Content-Type": "application/json",
                },
                json={
                    "model": self.model,
                    "messages": full_messages,
                    "tools": MCP_TOOLS_DEFINITION,
                    "tool_choice": "auto",
                    "temperature": 0.7,
                    "max_tokens": 2000,
                },
                timeout=60.0,
            )

            if response.status_code != 200:
                error_data = {}
                try:
                    error_data = response.json()
                except:
                    pass
                return {
                    "content": f"AI 服务暂时不可用 (HTTP {response.status_code})。请检查 API Key 设置。",
                    "tool_calls": self.tool_calls_log,
                }

            data = response.json()
            assistant_message = data["choices"][0]["message"]

        # Check if the model wants to call tools
        if assistant_message.get("tool_calls"):
            # Add assistant message to conversation
            full_messages.append(assistant_message)

            # Execute each tool call
            for tool_call in assistant_message["tool_calls"]:
                function_name = tool_call["function"]["name"]
                arguments = json.loads(tool_call["function"]["arguments"])

                # Execute the tool
                result = self._execute_tool(function_name, arguments)

                # Add tool result to conversation
                full_messages.append(
                    {"role": "tool", "tool_call_id": tool_call["id"], "content": result}
                )

            # Call LLM again with tool results
            async with httpx.AsyncClient() as client:
                response = await client.post(
                    f"{self.base_url}/chat/completions",
                    headers={
                        "Authorization": f"Bearer {self.api_key}",
                        "Content-Type": "application/json",
                    },
                    json={
                        "model": self.model,
                        "messages": full_messages,
                        "temperature": 0.7,
                        "max_tokens": 2000,
                    },
                    timeout=60.0,
                )

                if response.status_code != 200:
                    return {
                        "content": "获取工具数据后处理出错，请重试。",
                        "tool_calls": self.tool_calls_log,
                    }

                data = response.json()
                final_message = data["choices"][0]["message"]

            return {
                "content": final_message["content"],
                "tool_calls": self.tool_calls_log,
            }

        # No tool calls, just return the response
        return {
            "content": assistant_message["content"],
            "tool_calls": self.tool_calls_log,
        }


class MockAIChatService:
    """Mock AI chat service for demo mode without API key."""

    def __init__(self, user_id: str):
        self.user_id = user_id
        self.is_demo = True
        self.tool_calls_log = []

    def _execute_tool(self, tool_name: str, arguments: dict) -> str:
        """Execute a mock tool and return the result."""
        start_time = time.time()
        try:
            # Use mock data functions
            tool_map = {
                "list_pets": lambda: json.dumps(
                    get_mock_pets(self.user_id), ensure_ascii=False
                ),
                "get_pet": lambda: json.dumps(
                    get_mock_pet(arguments["pet_id"], self.user_id)
                    or {"error": "Pet not found"},
                    ensure_ascii=False,
                ),
                "list_weights": lambda: json.dumps(
                    get_mock_weights(
                        arguments.get("pet_id", ""),
                        self.user_id,
                        arguments.get("limit", 10),
                    ),
                    ensure_ascii=False,
                ),
                "list_expenses": lambda: json.dumps(
                    get_mock_expenses(
                        arguments.get("pet_id", ""),
                        self.user_id,
                        arguments.get("limit", 10),
                    ),
                    ensure_ascii=False,
                ),
                "list_events": lambda: json.dumps(
                    get_mock_events(
                        arguments.get("pet_id", ""),
                        self.user_id,
                        arguments.get("limit", 10),
                    ),
                    ensure_ascii=False,
                ),
                "get_pet_stats": lambda: json.dumps(
                    get_mock_pet_stats(arguments["pet_id"], self.user_id),
                    ensure_ascii=False,
                ),
                "search": lambda: json.dumps(
                    search_mock(arguments["pet_id"], self.user_id, arguments["q"]),
                    ensure_ascii=False,
                ),
                "create_weight": lambda: json.dumps(
                    {"success": True, "message": "Demo mode - weight recorded"},
                    ensure_ascii=False,
                ),
                "create_expense": lambda: json.dumps(
                    {"success": True, "message": "Demo mode - expense recorded"},
                    ensure_ascii=False,
                ),
                "create_event": lambda: json.dumps(
                    {"success": True, "message": "Demo mode - event recorded"},
                    ensure_ascii=False,
                ),
                "parse_and_create": lambda: json.dumps(
                    {"success": True, "message": "Demo mode - record created"},
                    ensure_ascii=False,
                ),
            }

            if tool_name not in tool_map:
                result = json.dumps({"error": f"Unknown tool: {tool_name}"})
            else:
                result = tool_map[tool_name]()

            duration_ms = int((time.time() - start_time) * 1000)
            self.tool_calls_log.append(
                {
                    "name": tool_name,
                    "arguments": arguments,
                    "result": result,
                    "status": "success",
                    "duration": duration_ms,
                }
            )
            return result

        except Exception as e:
            duration_ms = int((time.time() - start_time) * 1000)
            error_msg = f"{type(e).__name__}: {str(e)}"
            self.tool_calls_log.append(
                {
                    "name": tool_name,
                    "arguments": arguments,
                    "result": json.dumps({"error": error_msg}),
                    "status": "error",
                    "duration": duration_ms,
                }
            )
            return json.dumps({"error": error_msg})

    async def chat(self, messages: list[dict]) -> dict:
        """Provide mock responses for demo mode."""
        if not messages:
            return {
                "content": "你好！我是 Hay!Pet AI 助手。请问有什么可以帮你的？",
                "tool_calls": [],
            }

        last_message = messages[-1]["content"].lower()

        # Simulate tool calls based on user input
        if "健康" in last_message or "health" in last_message:
            pets_result = self._execute_tool("list_pets", {})
            pets = json.loads(pets_result)
            if pets:
                pet_id = pets[0]["id"]
                pet_result = self._execute_tool("get_pet", {"pet_id": pet_id})
                pet = json.loads(pet_result)
                weights_result = self._execute_tool(
                    "list_weights", {"pet_id": pet_id, "limit": 5}
                )
                weights = json.loads(weights_result)
                events_result = self._execute_tool(
                    "list_events", {"pet_id": pet_id, "limit": 5}
                )
                events = json.loads(events_result)
                stats_result = self._execute_tool("get_pet_stats", {"pet_id": pet_id})
                stats = json.loads(stats_result)
                latest_weight = weights[0] if weights else None
                recent_events = "、".join(
                    [e.get("description", "") for e in events[:3] if e.get("description")]
                )
                content = (
                    f"这是 {pet.get('name', pets[0]['name'])} 的健康总结：\n\n"
                    f"- 档案基准：{pet.get('species') or pet.get('type') or '未设置品种'}，"
                    f"性别 {pet.get('gender') or '未设置'}，生日 {pet.get('birth_date') or '未设置'}。\n"
                    f"- 最新体重：{latest_weight['weight']}{latest_weight.get('unit', '')}"
                    f"（{latest_weight['date'][:10]}）。\n"
                    f"- 近期事件：{recent_events or '暂无事件记录'}。\n"
                    f"- 记录完整度：体重 {stats.get('weight_records', 0)} 条，"
                    f"事件 {stats.get('event_records', 0)} 条，照片 {stats.get('photos', 0)} 张。\n\n"
                    "建议继续保持体重、体检/疫苗/驱虫事件和异常状态备注的连续记录。"
                )
            else:
                content = "你还没有添加宠物哦，先去添加一只宠物吧！"

        elif "体重" in last_message or "weight" in last_message:
            pets_result = self._execute_tool("list_pets", {})
            pets = json.loads(pets_result)
            if pets:
                weights_result = self._execute_tool(
                    "list_weights", {"pet_id": pets[0]["id"], "limit": 5}
                )
                weights = json.loads(weights_result)
                if weights:
                    weight_list = "\n".join(
                        [f"- {w['date'][:10]}: {w['weight']}kg" for w in weights[:3]]
                    )
                    content = f"根据记录，{pets[0]['name']}最近的体重记录如下：\n{weight_list}\n\n体重看起来比较稳定，继续保持观察哦！"
                else:
                    content = (
                        f"{pets[0]['name']}暂时还没有体重记录，建议定期记录体重变化。"
                    )
            else:
                content = "你还没有添加宠物哦，先去添加一只宠物吧！"

        elif (
            "花费" in last_message or "expense" in last_message or "钱" in last_message
        ):
            pets_result = self._execute_tool("list_pets", {})
            pets = json.loads(pets_result)
            if pets:
                expenses_result = self._execute_tool(
                    "list_expenses", {"pet_id": pets[0]["id"], "limit": 5}
                )
                expenses = json.loads(expenses_result)
                if expenses:
                    total = sum(e.get("amount", 0) for e in expenses)
                    expense_list = "\n".join(
                        [
                            f"- {e['date']}: {e['category']} ¥{e['amount']}"
                            for e in expenses[:3]
                        ]
                    )
                    content = f"{pets[0]['name']}最近的花费记录：\n{expense_list}\n\n最近共花费 ¥{total}，记得合理控制预算哦！"
                else:
                    content = f"{pets[0]['name']}暂时还没有花费记录。"
            else:
                content = "你还没有添加宠物哦，先去添加一只宠物吧！"

        elif "事件" in last_message or "event" in last_message:
            pets_result = self._execute_tool("list_pets", {})
            pets = json.loads(pets_result)
            if pets:
                events_result = self._execute_tool(
                    "list_events", {"pet_id": pets[0]["id"], "limit": 5}
                )
                events = json.loads(events_result)
                if events:
                    event_list = "\n".join(
                        [f"- {e['date'][:10]}: {e['description']}" for e in events[:3]]
                    )
                    content = f"{pets[0]['name']}最近的事件记录：\n{event_list}\n\n记得定期带宠物体检哦！"
                else:
                    content = f"{pets[0]['name']}暂时还没有事件记录。"
            else:
                content = "你还没有添加宠物哦，先去添加一只宠物吧！"

        elif "统计" in last_message or "stats" in last_message:
            pets_result = self._execute_tool("list_pets", {})
            pets = json.loads(pets_result)
            if pets:
                stats_result = self._execute_tool(
                    "get_pet_stats", {"pet_id": pets[0]["id"]}
                )
                stats = json.loads(stats_result)
                content = f"{stats.get('pet_name', pets[0]['name'])}的数据统计：\n- 体重记录: {stats.get('weight_records', 0)}条\n- 花费记录: {stats.get('expense_records', 0)}条\n- 事件记录: {stats.get('event_records', 0)}条\n- 照片: {stats.get('photos', 0)}张"
            else:
                content = "你还没有添加宠物哦，先去添加一只宠物吧！"

        else:
            content = "你好！我是 Hay!Pet AI 助手\n\n你可以问我关于宠物的问题，比如：\n- 小白最近体重怎么样？\n- 本月花费统计\n- 最近有什么事件？\n- 宠物数据统计\n\n我会帮你查询数据并分析！"

        return {"content": content, "tool_calls": self.tool_calls_log}
