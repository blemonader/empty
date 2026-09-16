/// 组件数据模型：描述一个动态组件的全部配置
class CompModel {
  // 显示文本
  final String text;
  // 组件高度
  final double height;
  // 背景色(十六进制字符串 #FFFFFF)
  final String colorHex;
  // 边距属性
  final double left;
  final double top;
  final double width;

  // 构造函数
  CompModel({
    //required 关键字表示这些参数必须提供，确保创建对象时数据完整。
    required this.text,
    required this.height,
    required this.colorHex,
    this.left = 10,
    this.top = 80,
    this.width = double.infinity,
  });

  // 对象 → JSON 映射（保存到本地用）
  Map<String, dynamic> toJson() {
    return {
      "text": text,
      "height": height,
      "colorHex": colorHex,
      "left": left,
      "top": top,
      "width": width,
    };
  }

  // JSON 映射 → 对象（从本地读取用）
  static CompModel fromJson(Map<String, dynamic> json) {
    return CompModel(
      text: json["text"] ?? "",
      height: json["height"] ?? 80.0,
      colorHex: json["colorHex"] ?? "#FFFFFF",
      // 这里使用了 非空判断符（ null-aware operator）?? 来提供默认值，防止数据不完整导致错误。
      // 语法是：表达式1 ?? 表达式2，如果表达式1的结果为 null，则返回表达式2的结果
      left: json["left"] ?? 10.0,
      top: json["top"] ?? 80.0,
      width: json["width"] ?? double.infinity,
    );
  }
}
