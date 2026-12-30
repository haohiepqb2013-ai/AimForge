using System;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Windows.Forms;
using Microsoft.Win32;

class AimForge {
    [DllImport("kernel32.dll", SetLastError=true)]
    static extern bool GetSystemCpuSetInformation(byte[] data, uint size, out uint length, IntPtr process, uint flags);

    // Only opt in the measured CPU. Never assume that logical IDs are contiguous.
    static void SelectCores(Process game) {
        try {
            string cpu = Registry.GetValue(@"HKEY_LOCAL_MACHINE\HARDWARE\DESCRIPTION\System\CentralProcessor\0","ProcessorNameString","") as string;
            if (cpu == null || !cpu.Contains("i5-12450H")) return;
            uint bytes;
            GetSystemCpuSetInformation(null,0,out bytes,game.Handle,0);
            if (bytes < 32 || bytes > 1048576) return;
            byte[] data=new byte[bytes];
            if (!GetSystemCpuSetInformation(data,bytes,out bytes,game.Handle,0)) return;
            long available=game.ProcessorAffinity.ToInt64(), fast=0;
            int cores=0;
            for(int i=0;i<bytes;) {
                if(bytes-i<8) return;
                int size=BitConverter.ToInt32(data,i);
                if(size<8 || size>bytes-i) return;
                if(BitConverter.ToInt32(data,i+4)==0) {
                    if(size<32 || BitConverter.ToUInt16(data,i+12)!=0 || data[i+14]>=64) return;
                    long bit=1L<<data[i+14];
                    if(data[i+18]>0 && (available & bit)!=0 && (data[i+19]&2)==0) {
                        fast|=bit;
                        cores++;
                    }
                }
                i+=size;
            }
            if(cores==8 && fast!=available) game.ProcessorAffinity=new IntPtr(fast);
        } catch(Exception) { /* Unsupported topology or access denied: leave Windows defaults. */ }
    }

    [STAThread] static int Main(string[] args) {
        try {
            string root=AppDomain.CurrentDomain.BaseDirectory;
            bool test=Array.IndexOf(args,"--test")>=0;
            var info=new ProcessStartInfo(Path.Combine(root,"engine","Godot.exe"),
                "--path . --log-file forge.log"+(test?" --headless --quit-after 85 -- --test":""));
            info.WorkingDirectory=root;
            info.UseShellExecute=false;
            info.CreateNoWindow=true;
            string local=Path.Combine(root,"local");
            Directory.CreateDirectory(local);
            info.EnvironmentVariables["APPDATA"]=local;
            info.EnvironmentVariables["LOCALAPPDATA"]=local;
            using(var game=Process.Start(info)) {
                if(Array.IndexOf(args,"--windows-cpu")<0) SelectCores(game);
                game.WaitForExit();
                return game.ExitCode;
            }
        } catch(Exception e) { MessageBox.Show(e.Message,"Aim Forge"); return 1; }
    }
}
