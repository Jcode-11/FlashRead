# FlashRead 现代 Markdown 阅读与创作工作台

> [!TIP]
> **欢迎使用全新升级的 FlashRead** —— 支持多文档标签栏、`Ctrl+F` 页内高亮搜索、交互式待办勾选、分屏同步滚动、图表无损放大预览与 8 套全局主题。

## 核心交互亮点一览

| 功能模块 | 快捷方式 / 交互操作 | 现代化体验 |
| --- | --- | --- |
| **多文档标签栏** | 顶部标签一键切换 / `Ctrl+W` 关闭 | 多篇文档并行对照阅读，零延迟秒切 |
| **页内关键词搜索** | `Ctrl+F` 开启搜索栏 / `Enter` 跳转 | 全文高亮匹配词，自动平滑滚动居中 |
| **工作区多级目录** | 左侧目录树展开折叠 + 实时名称筛选 | 单击保持纯净阅读，双击直接分屏编辑 |
| **分屏同步与自动保存** | `Ctrl+E` 切换模式 / 列表智能续行 | 左右滚动实时联动，支持停止输入自动落盘 |
| **代码与图表卡片** | 自动换行、长代码折叠、图表滚轮缩放 | 随心切换 8 套主题，图表色彩自动适配 |

### 今日阅读与写作待办清单 (可直接点击勾选)

- [x] 升级多文档 Tab 标签栏与多级工作区文件夹目录树
- [x] 新增顶部阅读进度条、阅读时长统计与字号/版心宽度调节 (`A-` / `A+` / `宽屏`)
- [x] 支持代码块一键复制、自动换行、长代码折叠与 Mermaid 图表全屏放大预览
- [ ] 试试点击上方工具栏切换 **阅读 / 分屏 / 编辑** 模式，或按 `Ctrl+F` 搜索关键词

---

## 1. C++ (Modern C++20)

```cpp
#include <iostream>
#include <vector>
#include <string>
#include <memory>

// 定义一个文档控制器
class DocumentController final {
public:
    explicit DocumentController(std::string title)
        : m_title(std::move(title)) {}

    [[nodiscard]] std::string title() const { return m_title; }
    void render() const {
        std::cout << "[Render] " << m_title << " rendered successfully!\n";
    }

private:
    std::string m_title;
};

int main(int argc, char *argv[]) {
    auto doc = std::make_unique<DocumentController>("FlashRead C++20");
    doc->render();
    return 0;
}
```

---

## 2. Python

```python
import sys
from dataclasses import dataclass
from typing import List, Optional

@dataclass
class CodeSnippet:
    language: str
    code: str
    line_count: int = 0

    def format_badge(self) -> str:
        """返回语言角标"""
        return f"[{self.language.upper()}] ({self.line_count} lines)"

def process_snippets(snippets: List[CodeSnippet]) -> Optional[str]:
    for snippet in snippets:
        if snippet.language == "python":
            print(f"Highlighted: {snippet.format_badge()}")
    return "Done"
```

---

## 3. TypeScript / JavaScript

```typescript
interface ThemeConfig {
    id: string;
    accent: string;
    isDark: boolean;
}

export async function loadDocument(path: string): Promise<ThemeConfig> {
    const response = await fetch(`/api/docs?path=${encodeURIComponent(path)}`);
    const data = await response.json();
    console.log("Document loaded:", data);
    return {
        id: "github-dark",
        accent: "#79b68f",
        isDark: true
    };
}
```

---

## 4. Rust

```rust
use std::collections::HashMap;

pub struct SyntaxEngine {
    languages: HashMap<String, String>,
}

impl SyntaxEngine {
    pub fn new() -> Self {
        let mut languages = HashMap::new();
        languages.insert(String::from("rs"), String::from("Rust"));
        SyntaxEngine { languages }
    }

    pub fn highlight(&self, code: &str) -> Result<usize, &'static str> {
        if code.is_empty() {
            Err("Code cannot be empty")
        } else {
            Ok(code.len())
        }
    }
}
```

---

## 5. SQL

```sql
SELECT 
    u.id, 
    u.username, 
    COUNT(d.id) AS document_count
FROM users u
LEFT JOIN documents d ON u.id = d.user_id
WHERE u.status = 'active'
GROUP BY u.id, u.username
HAVING COUNT(d.id) > 5
ORDER BY document_count DESC
LIMIT 10;
```

---

## 6. JSON & YAML

```json
{
  "name": "FlashRead",
  "version": "1.0.0",
  "native": true,
  "theme": "github-dark",
  "features": ["diagrams", "syntax-highlighting", "async-loading"],
  "stats": {
    "fps": 60,
    "memory_mb": 45
  }
}
```

```yaml
version: '3.8'
services:
  flashread:
    image: flashread:latest
    environment:
      - THEME=vscode-dark
      - PERFORMANCE_MODE=high
    restart: always
```

---

## 7. Git Diff

```diff
diff --git a/src/MarkdownRenderer.cpp b/src/MarkdownRenderer.cpp
--- a/src/MarkdownRenderer.cpp
+++ b/src/MarkdownRenderer.cpp
@@ -10,6 +10,8 @@
- // Monochrome pre block
+ QString highlightedHtml = Syntax::SyntaxHighlighter::highlightToHtml(rawCode, lang);
```

---

## 8. 原生 Mermaid 流程图

```mermaid
graph TD
    Source[Markdown 源码] --> Lexer[原生 C++ 语法词法分析]
    Lexer --> Tokenizer{语言识别}
    Tokenizer -->|C++/Python/JS/Rust/SQL| ColorSpan[CSS 语法色彩渲染]
    Tokenizer -->|Mermaid| SvgEngine[原生 SVG 矢量排版]
    ColorSpan --> Display[沉浸式极速阅读]
    SvgEngine --> Display
```
