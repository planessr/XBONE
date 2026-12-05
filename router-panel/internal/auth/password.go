package auth

import (
	"crypto/hmac"
	"crypto/rand"
	"crypto/sha256"
	"encoding/binary"
	"encoding/hex"
	"fmt"
	"strconv"
	"strings"
)

// 口令哈希格式：pbkdf2$<iterations>$<saltHex>$<hashHex>
// 仅使用标准库（PBKDF2-HMAC-SHA256），不引入外部依赖。
const hashPrefix = "pbkdf2"

const pbkdf2Iterations = 100_000

// HashPassword 由明文口令生成加盐哈希串。
func HashPassword(password string) (string, error) {
	salt := make([]byte, 16)
	if _, err := rand.Read(salt); err != nil {
		return "", err
	}
	key := pbkdf2([]byte(password), salt, pbkdf2Iterations, sha256.Size)
	return fmt.Sprintf("%s$%d$%s$%s",
		hashPrefix, pbkdf2Iterations, hex.EncodeToString(salt), hex.EncodeToString(key)), nil
}

// VerifyPassword 校验明文口令是否匹配存储值。
// 存储值为哈希串时走恒定时间比对；仍是明文（过渡期配置）时直接相等比较。
func VerifyPassword(password, stored string) bool {
	if stored == "" {
		return false
	}
	parts := strings.Split(stored, "$")
	if len(parts) != 4 || parts[0] != hashPrefix {
		// 兼容历史明文口令配置。
		return hmac.Equal([]byte(password), []byte(stored))
	}
	iter, err := strconv.Atoi(parts[1])
	if err != nil || iter <= 0 {
		return false
	}
	salt, err := hex.DecodeString(parts[2])
	if err != nil {
		return false
	}
	want, err := hex.DecodeString(parts[3])
	if err != nil {
		return false
	}
	got := pbkdf2([]byte(password), salt, iter, len(want))
	return hmac.Equal(got, want)
}

// pbkdf2 计算 PBKDF2-HMAC-SHA256 派生密钥。
func pbkdf2(password, salt []byte, iter, keyLen int) []byte {
	hashSize := sha256.Size
	numBlocks := (keyLen + hashSize - 1) / hashSize
	dk := make([]byte, 0, numBlocks*hashSize)

	for i := 1; i <= numBlocks; i++ {
		mac := hmac.New(sha256.New, password)
		var block [4]byte
		binary.BigEndian.PutUint32(block[:], uint32(i))
		mac.Write(salt)
		mac.Write(block[:])
		u := mac.Sum(nil)

		t := make([]byte, len(u))
		copy(t, u)

		for n := 1; n < iter; n++ {
			mac = hmac.New(sha256.New, password)
			mac.Write(u)
			u = mac.Sum(nil)
			for j := range t {
				t[j] ^= u[j]
			}
		}
		dk = append(dk, t...)
	}
	return dk[:keyLen]
}
