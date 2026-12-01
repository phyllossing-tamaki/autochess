"""像素化工具 - 图形操作面板 (GUI)

功能：
    - 打开图片并显示原图 / 处理结果
    - 实时调节参数：粒度(block)、调色板量化
    - 自定义调色板文件加载
    - 画笔绘制：在结果图上点击/拖动绘制像素，支持选色、橡皮擦、撤销、清除
    - 下载处理结果（可打开所在文件夹）

依赖：Python 自带 tkinter + Pillow
运行：python pixelate_gui.py
"""

import tkinter as tk
from tkinter import colorchooser, filedialog, messagebox, ttk
from PIL import Image, ImageTk

from pixelate import pixelate


class PixelateGUI:
    def __init__(self, root):
        self.root = root
        root.title("像素化工具 - Pixelate")
        root.geometry("1000x720")

        self.src_img = None      # 原始 PIL 图像
        self.orig_size = None
        self.base_img = None     # 未绘制的处理结果（基础层）
        self.drawn_img = None    # 结果工作副本（可绘制）

        # 绘制状态
        self.pen_color = (40, 30, 30)
        self.pen_size = 1
        self.erasing = False
        self.undo_stack = []

        self._build_ui()
        self._bind_events()

    # ---------- UI ----------
    def _build_ui(self):
        top = ttk.Frame(self.root, padding=8)
        top.pack(side=tk.TOP, fill=tk.X)

        # 打开按钮
        self.btn_open = ttk.Button(top, text="打开图片", command=self.open_image)
        self.btn_open.pack(side=tk.LEFT)

        # 参数区
        params = ttk.LabelFrame(top, text="参数", padding=6)
        params.pack(side=tk.LEFT, padx=10, fill=tk.X, expand=True)

        # 粒度
        ttk.Label(params, text="粒度 (block):").grid(row=0, column=0, sticky="w", padx=4)
        self.var_block = tk.IntVar(value=12)
        self.scale_block = ttk.Scale(params, from_=1, to=64, variable=self.var_block,
                                     command=lambda v: self._on_change())
        self.scale_block.grid(row=0, column=1, sticky="ew", padx=4)
        self.lbl_block = ttk.Label(params, text="12")
        self.lbl_block.grid(row=0, column=2, padx=4)

        # 调色板量化
        ttk.Label(params, text="限色:").grid(row=1, column=0, sticky="w", padx=4)
        self.var_colors = tk.IntVar(value=0)
        self.combo_colors = ttk.Combobox(params, textvariable=self.var_colors, width=6,
                                         values=[0, 8, 12, 16, 24, 32, 64])
        self.combo_colors.grid(row=1, column=1, sticky="w", padx=4)
        self.lbl_color_hint = ttk.Label(params, text="0=不限色")
        self.lbl_color_hint.grid(row=1, column=2, sticky="w")

        # 自定义调色板
        ttk.Label(params, text="调色板文件:").grid(row=2, column=0, sticky="w", padx=4)
        self.var_palette = tk.StringVar(value="")
        ttk.Entry(params, textvariable=self.var_palette, width=18).grid(
            row=2, column=1, columnspan=2, sticky="ew", padx=4)
        ttk.Button(params, text="浏览", command=self._browse_palette).grid(row=2, column=3)
        ttk.Button(params, text="清除", command=self._clear_palette).grid(row=2, column=4)

        params.columnconfigure(1, weight=1)

        # 预览区 - 固定尺寸容器，图片在其中缩放，避免布局被撑大
        preview = ttk.Frame(self.root, padding=8)
        preview.pack(side=tk.TOP, fill=tk.BOTH, expand=True)

        self.preview_w = 480
        self.preview_h = 420

        self.lbl_orig = ttk.Label(preview, text="原图", anchor=tk.CENTER, relief=tk.SUNKEN)
        self.lbl_orig.place(relx=0, rely=0, relwidth=0.5, relheight=1)
        self.lbl_out = ttk.Label(preview, text="结果", anchor=tk.CENTER, relief=tk.SUNKEN)
        self.lbl_out.place(relx=0.5, rely=0, relwidth=0.5, relheight=1)

        # 底部
        bottom = ttk.Frame(self.root, padding=8)
        bottom.pack(side=tk.BOTTOM, fill=tk.X)

        # 第一行：状态栏 + 导出尺寸 + 下载
        row0 = ttk.Frame(bottom)
        row0.pack(fill=tk.X)
        self.btn_save = ttk.Button(row0, text="下载结果", command=self.save_image,
                                   state=tk.DISABLED)
        self.btn_save.pack(side=tk.RIGHT)

        ttk.Label(row0, text="导出尺寸:").pack(side=tk.RIGHT, padx=(0, 8))
        self.var_export_w = tk.StringVar(value="")
        self.var_export_h = tk.StringVar(value="")
        self.entry_export_w = ttk.Entry(row0, textvariable=self.var_export_w, width=5)
        self.entry_export_w.pack(side=tk.RIGHT)
        ttk.Label(row0, text="×").pack(side=tk.RIGHT)
        self.entry_export_h = ttk.Entry(row0, textvariable=self.var_export_h, width=5)
        self.entry_export_h.pack(side=tk.RIGHT)
        ttk.Label(row0, text="(留空=原尺寸)", foreground="#888").pack(side=tk.RIGHT)

        self.lbl_status = ttk.Label(row0, text="打开一张图片开始")
        self.lbl_status.pack(side=tk.LEFT)

        # 第二行：绘制工具栏
        draw = ttk.LabelFrame(bottom, text="画笔绘制（在结果图上点击/拖动）", padding=4)
        draw.pack(fill=tk.X, pady=(6, 0))

        ttk.Label(draw, text="颜色:").pack(side=tk.LEFT)
        self.btn_color = tk.Button(draw, width=2, bg=self._rgb_hex(self.pen_color),
                                   relief=tk.RAISED, command=self.pick_color)
        self.btn_color.pack(side=tk.LEFT, padx=(2, 6))

        ttk.Button(draw, text="选色", command=self.pick_color).pack(side=tk.LEFT)

        self.var_pick = tk.BooleanVar(value=False)
        ttk.Checkbutton(draw, text="取色(左键)", variable=self.var_pick,
                        command=self._on_draw_tool_change).pack(side=tk.LEFT, padx=2)
        self.lbl_pick_hint = ttk.Label(draw, text="右键也可直接取色", foreground="#888")
        self.lbl_pick_hint.pack(side=tk.LEFT, padx=2)

        # 预设色板
        for name, c in [("黑", (0, 0, 0)), ("白", (255, 255, 255)), ("红", (200, 50, 50)),
                        ("橙", (230, 140, 40)), ("黄", (240, 220, 70)), ("绿", (80, 170, 80)),
                        ("青", (60, 160, 170)), ("蓝", (60, 80, 180)), ("紫", (140, 70, 170)),
                        ("棕", (110, 70, 40))]:
            ttk.Button(draw, text=name, width=2,
                       command=lambda c=c: self.set_pen_color(c)).pack(side=tk.LEFT, padx=2)

        ttk.Label(draw, text="大小:").pack(side=tk.LEFT, padx=(10, 2))
        self.var_pen_size = tk.IntVar(value=1)
        ttk.Spinbox(draw, from_=1, to=8, width=3, textvariable=self.var_pen_size,
                    command=self._on_draw_tool_change).pack(side=tk.LEFT)

        self.var_erase = tk.BooleanVar(value=False)
        ttk.Checkbutton(draw, text="橡皮擦", variable=self.var_erase,
                        command=self._on_draw_tool_change).pack(side=tk.LEFT, padx=6)

        ttk.Button(draw, text="撤销", command=self.undo_draw).pack(side=tk.LEFT, padx=2)
        ttk.Button(draw, text="清除绘制", command=self.clear_draw).pack(side=tk.LEFT, padx=2)

    def _bind_events(self):
        self.var_block.trace_add("write", lambda *a: self._on_change())
        self.var_colors.trace_add("write", lambda *a: self._on_change())
        self.var_palette.trace_add("write", lambda *a: self._on_change())
        # 结果图鼠标绘制
        self.lbl_out.bind("<Button-1>", self._on_draw_start)
        self.lbl_out.bind("<B1-Motion>", self._on_draw_drag)
        self.lbl_out.bind("<ButtonRelease-1>", self._on_draw_end)
        self.lbl_out.bind("<Button-3>", self._on_pick_right)

    # ---------- 事件 ----------
    def _on_change(self):
        self.lbl_block.config(text=str(self.var_block.get()))
        self._update_preview()

    def open_image(self):
        path = filedialog.askopenfilename(
            filetypes=[("图片", "*.png *.jpg *.jpeg *.bmp *.gif"), ("所有文件", "*.*")])
        if not path:
            return
        try:
            img = Image.open(path).convert("RGB")
        except Exception as e:
            messagebox.showerror("错误", f"无法打开图片:\n{e}")
            return
        self.src_img = img
        self.orig_size = img.size
        self._reset_draw()
        self.btn_save.config(state=tk.NORMAL)
        self.lbl_status.config(text=f"已打开: {path}  {img.size[0]}x{img.size[1]}")
        self._update_preview()

    def _browse_palette(self):
        path = filedialog.askopenfilename(filetypes=[("文本", "*.txt"), ("所有文件", "*.*")])
        if path:
            self.var_palette.set(path)

    def _clear_palette(self):
        self.var_palette.set("")

    # ---------- 画笔绘制 ----------
    @staticmethod
    def _rgb_hex(c):
        return "#%02x%02x%02x" % c

    def set_pen_color(self, c):
        self.pen_color = c
        self.btn_color.config(bg=self._rgb_hex(c))

    def pick_color(self):
        rgb, _hex = colorchooser.askcolor(color=self._rgb_hex(self.pen_color))
        if rgb:
            self.set_pen_color(tuple(int(v) for v in rgb))

    def _on_draw_tool_change(self):
        self.erasing = self.var_erase.get()
        if self.var_pick.get():
            self.var_erase.set(False)
            self.erasing = False

    def _pick_from_img(self, event):
        """从 drawn_img 取色，成功返回 True"""
        if self.drawn_img is None:
            return False
        pos = self._pos_to_block(event)
        if pos is None:
            return False
        self.set_pen_color(self.drawn_img.getpixel(pos))
        return True

    def _on_pick_right(self, event):
        if self._pick_from_img(event):
            self.lbl_status.config(text="已取色: " + str(self.pen_color))

    def _on_pick_left(self, event):
        if self._pick_from_img(event):
            self.var_pick.set(False)
            self.lbl_status.config(text="已取色: " + str(self.pen_color))

    def _reset_draw(self):
        """重新生成基础层和工作层（打开图片/调整参数时调用）"""
        if self.src_img is None:
            return
        self.base_img = self._process()
        self.drawn_img = self.base_img.copy()
        self.undo_stack.clear()

    def _on_change(self):
        self.lbl_block.config(text=str(self.var_block.get()))
        self._reset_draw()
        self._update_preview()

    def _pos_to_block(self, event):
        """鼠标坐标 -> 结果图 block 左上角像素坐标（与显示网格严格一致）"""
        label_w = max(self.lbl_out.winfo_width(), 100)
        label_h = max(self.lbl_out.winfo_height(), 100)
        if self.drawn_img is None:
            return None
        img_w, img_h = self.drawn_img.size
        block = max(1, self.var_block.get())
        cols, rows = img_w // block, img_h // block
        if cols <= 0 or rows <= 0:
            return None
        block_screen = max(1, int(min(label_w / cols, label_h / rows)))
        disp_w, disp_h = cols * block_screen, rows * block_screen
        off_x = (label_w - disp_w) // 2
        off_y = (label_h - disp_h) // 2
        sx, sy = event.x - off_x, event.y - off_y
        col, row = sx // block_screen, sy // block_screen
        if 0 <= col < cols and 0 <= row < rows:
            return col * block, row * block
        return None

    def _paint_block(self, bx, by):
        if self.drawn_img is None:
            return
        block = max(1, self.var_block.get())
        size = self.var_pen_size.get()
        color = None if self.erasing else self.pen_color
        self._apply_block(bx, by, block, size, color)
        self._refresh_result()

    def _apply_block(self, bx, by, block, size, color):
        """把以 (bx,by) 为左上角、size 个 block 见方的区域涂色或擦除"""
        img_w, img_h = self.drawn_img.size
        px0 = min(bx, img_w - 1)
        py0 = min(by, img_h - 1)
        px1 = min(bx + block * size, img_w)
        py1 = min(by + block * size, img_h)
        if px1 <= px0 or py1 <= py0:
            return
        if color is None:  # 橡皮擦：从基础层恢复
            region = self.base_img.crop((px0, py0, px1, py1))
        else:  # 画笔：填色
            region = Image.new("RGB", (px1 - px0, py1 - py0), color)
        self.drawn_img.paste(region, (px0, py0))

    def _on_draw_start(self, event):
        if self.drawn_img is None:
            return
        if self.var_pick.get():
            self._on_pick_left(event)
            return
        if len(self.undo_stack) >= 40:
            self.undo_stack.pop(0)
        self.undo_stack.append(self.drawn_img.copy())
        pos = self._pos_to_block(event)
        if pos:
            self._paint_block(*pos)

    def _on_draw_drag(self, event):
        if self.drawn_img is None:
            return
        pos = self._pos_to_block(event)
        if pos:
            self._paint_block(*pos)

    def _on_draw_end(self, event):
        pass

    def undo_draw(self):
        if not self.undo_stack or self.drawn_img is None:
            return
        self.drawn_img = self.undo_stack.pop()
        self._refresh_result()

    def clear_draw(self):
        if self.drawn_img is None:
            return
        self.drawn_img = self.base_img.copy()
        self.undo_stack.clear()
        self._refresh_result()

    def _refresh_result(self):
        max_w = max(self.lbl_out.winfo_width(), 100)
        max_h = max(self.lbl_out.winfo_height(), 100)
        disp = self._fit_result(self.drawn_img, max_w, max_h)
        self._out_photo = ImageTk.PhotoImage(disp)
        self.lbl_out.config(image=self._out_photo, text="")

    # ---------- 处理 ----------
    def _process(self):
        if self.src_img is None:
            return None
        pal_path = self.var_palette.get().strip() or None
        colors = self.var_colors.get() if self.var_colors.get() > 0 else 0
        return pixelate(self.src_img, max(1, self.var_block.get()),
                        palette_path=pal_path, colors=colors)

    def _fit_result(self, img, max_w, max_h):
        """结果图按 block 网格整数缩放：每个 block 固定为整数个屏幕像素。

        关键：显式按 block 采样（取每格左上角像素），而不是 Image.resize
        比例重采样，避免非整除宽度时的位置漂移，与 _pos_to_block 完全对齐。
        """
        w, h = img.size
        block = max(1, self.var_block.get())
        cols, rows = w // block, h // block
        if cols <= 0 or rows <= 0:
            return img
        block_screen = max(1, int(min(max_w / cols, max_h / rows)))
        disp_w, disp_h = cols * block_screen, rows * block_screen

        # 采样 block 网格：第 (c,r) 格颜色 = 源图 (c*block, r*block) 像素
        src = img.load()
        small = Image.new("RGB", (cols, rows))
        small_px = small.load()
        for r in range(rows):
            for c in range(cols):
                small_px[c, r] = src[c * block, r * block]

        return small.resize((disp_w, disp_h), Image.NEAREST)

    def _fit_image(self, img, max_w, max_h):
        w, h = img.size
        ratio = min(max_w / w, max_h / h, 1.0)
        if ratio < 1.0:
            img = img.resize((int(w * ratio), int(h * ratio)), Image.NEAREST)
        return img

    def _update_preview(self):
        if self.src_img is None:
            return

        # 用 Label 实际尺寸（place 固定后不随图片变化，布局稳定）
        max_w = max(self.lbl_out.winfo_width(), 100)
        max_h = max(self.lbl_out.winfo_height(), 100)

        # 原图
        orig = self._fit_image(self.src_img, max_w, max_h)
        self._orig_photo = ImageTk.PhotoImage(orig)
        self.lbl_orig.config(image=self._orig_photo, text="")

        # 结果（工作副本，含绘制）— 按 block 网格整数缩放，与画笔对齐
        if self.drawn_img is not None:
            disp = self._fit_result(self.drawn_img, max_w, max_h)
            self._out_photo = ImageTk.PhotoImage(disp)
            self.lbl_out.config(image=self._out_photo, text="")

    def save_image(self):
        if self.drawn_img is None:
            return
        out = self.drawn_img

        # 导出尺寸（留空/非法则保持原尺寸）
        try:
            ew = int(self.var_export_w.get().strip())
        except ValueError:
            ew = 0
        try:
            eh = int(self.var_export_h.get().strip())
        except ValueError:
            eh = 0

        if ew > 0 and eh > 0:
            out = out.resize((ew, eh), Image.NEAREST)
            self.lbl_status.config(text=f"导出尺寸 {ew}x{eh}")
        elif ew > 0 or eh > 0:
            messagebox.showwarning("提示", "宽高需同时填写才能缩放，已按原尺寸导出")

        path = filedialog.asksaveasfilename(
            defaultextension=".png",
            filetypes=[("PNG", "*.png"), ("JPEG", "*.jpg"), ("所有文件", "*.*")])
        if path:
            out.save(path)
            self.lbl_status.config(text=f"已下载: {path}  ({out.size[0]}x{out.size[1]})")
            if messagebox.askyesno("完成", f"已下载到:\n{path}\n\n是否打开所在文件夹？"):
                self._open_folder(path)


def _open_folder(self, path):
    import os
    folder = os.path.dirname(os.path.abspath(path))
    try:
        if os.name == "nt":
            os.startfile(folder)
        else:
            import subprocess
            subprocess.Popen(["open", folder])
    except Exception:
        pass


def main():
    root = tk.Tk()
    app = PixelateGUI(root)
    root.mainloop()


if __name__ == "__main__":
    main()
