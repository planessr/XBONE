package sysctl

// ApplyIPv4Forward 打开 IPv4 转发。
//
// TUN 的 auto-route 只接管本机流量；路由器替局域网设备转发的那部分，
// 必须先把 ip_forward 打开，否则那些包根本不会被内核转给 TUN。
// 关闭时不回退原值：路由器上常还有别的转发在用，硬关会把正常网络打断。
func ApplyIPv4Forward(enable bool) error {
	if !enable {
		return nil
	}
	if readSysctl("net.ipv4.ip_forward") == "1" {
		return nil
	}
	return writeSysctl(map[string]string{
		"net.ipv4.ip_forward": "1",
	})
}
