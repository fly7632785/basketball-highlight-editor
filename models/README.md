# 模型目录

模型权重是独立的发布对象。提交或分发前必须确认权重、训练数据、推理框架和导出格式的授权，不能因为源码采用 MIT 就默认模型也可以公开。

## 桌面端

Engine 默认查找：

```text
models/bball_model.pt
```

也可以通过 `scripts/check_runtime.py --model /path/to/model.pt` 指定自定义路径。模型需要兼容当前检测脚本使用的类别和输入输出格式。

竖屏导出可读取本机的 COCO 人体检测权重 `models/local/yolo11n.pt`，也可用
`BHE_PORTRAIT_PERSON_MODEL=/绝对路径/yolo11n.pt` 指定。缺少该文件时，仍可跟球并用篮筐
或上一可信位置兜底。该路径只读取已存在的本地文件。

## 桌面投手分组

源码运行前，在仓库根目录执行 `.venv/bin/python scripts/prepare_shooter_models.py --output models/shooter`。Windows 使用同一脚本和已安装引擎依赖的 Python。脚本下载固定版本、校验 SHA-256 并用 CPU 加载两个模型；普通安装包已在构建时完成这些步骤。用户运行分组时只读本地文件。离线构建可传 `--source <缓存目录>` 或设置 `BHE_SHOOTER_MODEL_CACHE`。运行时可用 `BHE_SHOOTER_MODEL_DIR` 覆盖整个模型目录。

- DEIM-M 的第 6、7 类分别定位跳投和上篮／扣篮者；第 8 类是防守盖帽。模型 77,722,583 字节。[模型卡](https://huggingface.co/ortizeg/basketball-deim-m-640)
- Intel 的 0286 模型将整身裁图转成 256 个数，用来比较两次出手的人物外观。模型 6,147,141 字节，作者提供的原始 ONNX 文件名末尾为 0270。[Intel 模型清单](https://github.com/openvinotoolkit/open_model_zoo/blob/master/models/intel/person-reidentification-retail-0286/model.yml)

两份权重均按 Apache-2.0 分发。版本、下载来源、校验值及随包署名在 [shooter_resources](../engine/python/basketball_engine/adapters/shooter_resources/)。

## 移动端

移动端可能需要 ONNX 模型和对应的 Rust/ONNX Runtime。模型转换入口见 [`../scripts/export_mobile_model.py`](../scripts/export_mobile_model.py)，Android/iOS 原生构建边界见 [`../docs/architecture/MOBILE_RUNTIME_V1.md`](../docs/architecture/MOBILE_RUNTIME_V1.md)。

## 公开发布前

请保留模型来源、版本、哈希、许可证和训练数据授权记录。没有明确再分发许可时，只要求使用者自行准备模型，不要在 Release 附件或文档中提供未经核验的下载地址。
