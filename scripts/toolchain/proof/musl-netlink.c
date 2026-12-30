/* OVE-20261229-0001: if_nameindex and getifaddrs took any packet on their netlink socket for the kernel's. The program sends
 * one to itself that names an interface `forged0`, and looks whether if_nameindex lists it.
 *
 * Only a process with CAP_NET_ADMIN may send such a packet. The program makes a user and a network namespace of its own, where it
 * has that right and where nothing else is; it exits with 77 where the system does not let it. */
#define _GNU_SOURCE
#include <linux/netlink.h>
#include <linux/rtnetlink.h>
#include <net/if.h>
#include <sched.h>
#include <stdio.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/syscall.h>
#include <unistd.h>

static int forged;

/* In place of the C library's: if_nameindex opens its socket with it, and the packet is there before the kernel's answer. */
int socket(int domain, int type, int protocol) {
  int fd = syscall(SYS_socket, domain, type, protocol);
  if (domain != AF_NETLINK || fd < 0) return fd;
  struct sockaddr_nl to = {.nl_family = AF_NETLINK};
  socklen_t len = sizeof to;
  if (bind(fd, (struct sockaddr *)&to, sizeof to) || getsockname(fd, (struct sockaddr *)&to, &len)) return fd;
  struct {
    struct nlmsghdr h;
    struct ifinfomsg i;
    struct rtattr a;
    char name[8];
  } m = {.h = {.nlmsg_len = sizeof m, .nlmsg_type = RTM_NEWLINK, .nlmsg_seq = 1},
         .i = {.ifi_index = 4242},
         .a = {.rta_len = RTA_LENGTH(8), .rta_type = IFLA_IFNAME},
         .name = "forged0"};
  int from = syscall(SYS_socket, AF_NETLINK, SOCK_RAW | SOCK_CLOEXEC, NETLINK_ROUTE);
  forged = sendto(from, &m, sizeof m, 0, (struct sockaddr *)&to, sizeof to) == sizeof m;
  close(from);
  return fd;
}

int main(void) {
  if (unshare(CLONE_NEWUSER | CLONE_NEWNET)) {
    puts("netlink: not tried, no namespace of its own here");
    return 77;
  }
  struct if_nameindex *all = if_nameindex();
  if (!forged) {
    puts("netlink: not tried, the packet was not sent");
    return 77;
  }
  int believed = 0;
  for (struct if_nameindex *i = all; i && i->if_index; i++) believed |= !strcmp(i->if_name, "forged0");
  printf("netlink: the forged packet was %s\n", believed ? "believed" : all ? "ignored" : "not survived");
  return believed || !all;
}
