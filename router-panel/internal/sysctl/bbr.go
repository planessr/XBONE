// Package sysctl 负责把面板里的内核网络调优项（如 BBR 拥塞控制）应用到本机。
// 属于内核参数调优，不涉及防火墙转发/伪装规则；命令缺失或内核不支持时由调用方记日志，不阻断面板。
package sysctl

import (
	"fmt"
	"os"
	"os/exec"
	"strings"
)

// persistFile 开机持久化 BBR 设置的 sysctl 配置文件。
const persistFile = "/etc/sysctl.d/99-xbone-bbr.conf"

// ApplyBBR 开启或关闭内核 BBR 拥塞控制。
// 开启：尝试加载 tcp_bbr 模块，将拥塞控制切到 bbr、队列调度切到 fq，并写入持久化文件。
// 关闭：拥塞控制回退到 cubic，移除持久化文件；队列调度保持现状不强制回退。
func ApplyBBR(enable bool) error {
	if enable {
		// 模块可能已内置，加载失败忽略；最终以 /proc 里实际支持的算法为准。
		_ = exec.Command("modprobe", "tcp_bbr").Run()

		if err := writeSysctl(map[string]string{
			"net.ipv4.tcp_congestion_control": "bbr",
			"net.core.default_qdisc":         "fq",
		}); err != nil {
			return err
		}
		// 校验 BBR 是否真正可用；内核未内置 tcp_bbr 时这里仍是 cubic/reno。
		cc := strings.TrimSpace(readSysctl("net.ipv4.tcp_congestion_control"))
		if !strings.Contains(cc, "bbr") {
			return fmt.Errorf("BBR 未生效（内核可能未提供 tcp_bbr 模块），当前拥塞控制: %s", cc)
		}
		return os.WriteFile(persistFile, []byte(
			"net.ipv4.tcp_congestion_control=bbr\nnet.core.default_qdisc=fq\n"), 0o644)
	}

	if err := writeSysctl(map[string]string{
		"net.ipv4.tcp_congestion_control": "cubic",
	}); err != nil {
		return err
	}
	_ = os.Remove(persistFile)
	return nil
}

// writeSysctl 通过 sysctl -w 逐个写入键值；任一写入失败即返回错误。
func writeSysctl(kv map[string]string) error {
	for k, v := range kv {
		out, err := exec.Command("sysctl", "-w", k+"="+v).CombinedOutput()
		if err != nil {
			return fmt.Errorf("设置 %s=%s 失败: %v (%s)", k, v, err, strings.TrimSpace(string(out)))
		}
	}
	return nil
}

// readSysctl 读取 /proc 下的内核参数值。
func readSysctl(key string) string {
	path := "/proc/sys/" + strings.ReplaceAll(key, ".", "/")
	b, err := os.ReadFile(path)
	if err != nil {
		return ""
	}
	return string(b)
}
