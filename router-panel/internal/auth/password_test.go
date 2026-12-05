package auth

import "testing"

func TestHashVerifyRoundTrip(t *testing.T) {
	pwd := "secret-123456"
	hash, err := HashPassword(pwd)
	if err != nil {
		t.Fatal(err)
	}
	if hash == pwd {
		t.Fatal("哈希不应等于明文")
	}
	if !VerifyPassword(pwd, hash) {
		t.Fatal("正确口令应校验通过")
	}
	if VerifyPassword("wrong-pass", hash) {
		t.Fatal("错误口令不应通过")
	}
}

func TestVerifyPlaintextFallback(t *testing.T) {
	// 过渡期配置里仍是明文时，直接相等比较。
	if !VerifyPassword("abc123", "abc123") {
		t.Fatal("明文口令应匹配")
	}
	if VerifyPassword("abc123", "other") {
		t.Fatal("明文不匹配时应拒绝")
	}
}
