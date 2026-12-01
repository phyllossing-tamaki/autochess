# Pixelate - 像素化工具开发包

像素图片生成工具（nearest 降采样 + 限色 + 画笔绘制），Python 编写。

## 文件说明

| 文件 | 说明 |
| --- | --- |
| `pixelate.py` | 核心算法库（无 UI，可被命令行/GUI 共用） |
| `pixelate_gui.py` | 图形界面（调用 pixelate.py） |
| `gamepal.txt` | 自定义调色板示例 |
| `requirements.txt` | 依赖列表 |
| `exe/PixelateTool.exe` | 已打包的可执行文件（Windows，免装 Python） |

## 安装依赖

```bash
pip install -r requirements.txt
```

仅需 Pillow 一个依赖。

## 运行

```bash
# 图形界面（推荐）
python pixelate_gui.py

# 命令行
python pixelate.py 输入图片 输出图片 --block 12 --colors 16 --palette gamepal.txt
```

## 命令行参数

| 参数 | 说明 |
| --- | --- |
| `--block` | 马赛克粒度（色块像素数），默认 12 |
| `--colors` | 量化颜色数，0 表示不量化 |
| `--palette` | 自定义调色板文件路径 |

## GUI 功能

- 打开图片，原图/结果左右对比实时预览
- 调整粒度、限色、自定义调色板
- 画笔绘制：在结果图上点击/拖动绘制像素
  - 预设色板 + 系统取色器选色
  - 画笔大小 1~8
  - 橡皮擦（恢复原色）
  - 取色：右键直接取色，或勾选"取色"后左键取色
  - 撤销、清除绘制
- 下载处理结果（可打开所在文件夹）
- 导出尺寸：下载前可指定输出宽×高（像素），自动缩放；留空则保持原尺寸

## 打包成 exe（可选）

```bash
pip install pyinstaller
pyinstaller --onefile --windowed --name PixelateTool pixelate_gui.py
```

生成物在 `dist\PixelateTool.exe`，可放入本目录的 `exe\` 文件夹。

## 直接用 exe

`exe\PixelateTool.exe` 已打包，其他 Windows 设备**无需安装 Python**，双击即可运行。适合只使用工具、不修改代码的场景。