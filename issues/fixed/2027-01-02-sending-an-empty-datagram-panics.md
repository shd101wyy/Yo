# Sending an empty datagram panics

**Severity:** S3: `UdpSocket.send` and `send_to` panic on an empty list, and an empty datagram is a legal one.

**Status: FIXED** in v0.2.100 (2027-01-02). Found 2027-01-02 in the audit of std, by reading.

Both pass `data.ptr().unwrap()`, and a list that never held a byte has no buffer. The receiving side handles the same case (`.None => (*u8)("")`).

Fixed: an empty list sends from an empty constant. Test: `tests/net/udp.test.yo` ("an empty datagram is sent and received").
