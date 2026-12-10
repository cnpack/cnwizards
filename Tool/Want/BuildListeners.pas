{ WANT - A Build Management tool.
  BuildListeners.pas - 构建监听器基类（复刻原 BuildListeners.pas）。
  TBuildListener 在 WantClasses 中声明，此处提供可继承的基础实现。 }

{$I Want.inc}
unit BuildListeners;

interface

uses
  SysUtils, Classes, WantClasses;

type
  { 所有监听器的基类：默认不做任何输出。
    实现新监听器（如 GUI、日志文件）时覆盖 TBuildListener 的虚方法即可。 }
  TBasicListener = class(TBuildListener)
  end;

implementation

end.
