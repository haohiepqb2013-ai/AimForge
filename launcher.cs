using System;
using System.IO;
using System.Diagnostics;
using System.Windows.Forms;
class AimForge {
 [STAThread] static int Main(string[] args) {
  try {
   string root=AppDomain.CurrentDomain.BaseDirectory;
   bool test=args.Length==1 && args[0]=="--test";
   string options="--path . --log-file forge.log"+(test?" --headless --quit-after 20 -- --test":"");
   var info=new ProcessStartInfo(Path.Combine(root,"engine","Godot.exe"),options);
   info.WorkingDirectory=root;
   info.UseShellExecute=false;
   info.CreateNoWindow=true;
   info.EnvironmentVariables["APPDATA"]=Path.Combine(root,"local");
   info.EnvironmentVariables["LOCALAPPDATA"]=Path.Combine(root,"local");
   Directory.CreateDirectory(Path.Combine(root,"local"));
   using(var game=Process.Start(info)){game.WaitForExit();return game.ExitCode;}
  } catch(Exception e){MessageBox.Show(e.Message,"Aim Forge");return 1;}
 }
}
