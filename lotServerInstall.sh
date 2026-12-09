#!/bin/bash
# ==============================================
# lotServer 一键安装脚本 (自托管版)
# 所有依赖从 103.151.229.41:8080 拉取
# GitHub 源: https://github.com/1265578519/lotServer
# 归档日期: 2026-07-29
# ==============================================

SELF_HOST="https://raw.githubusercontent.com/xu5343/lotServer_bak/main"

function Welcome()
{
clear
echo -n "                      Local Time :   " && date "+%F [%T]       ";
echo "            ======================================================";
echo "            |                      lotServer                     |";
echo "            |                                     for Linux      |";
echo "            |----------------------------------------------------|";
echo "            |                  自托管版 -- 坚哥归档               |";
echo "            ======================================================";
echo "";
root_check;
mkdir -p /tmp
cd /tmp
}

function root_check()
{
if [[ $EUID -ne 0 ]]; then
  echo "Error:This script must be run as root!" 1>&2
  exit 1
fi
}

function pause()
{
read -n 1 -p "Press Enter to Continue..." INP
if [ "$INP" != '' ] ; then
  echo -ne '\b \n'
  echo "";
fi
}

function dep_check()
{
  apt-get >/dev/null 2>&1
  [ $? -le '1' ] && apt-get -y -qq install sed grep gawk ethtool >/dev/null 2>&1
  yum >/dev/null 2>&1
  [ $? -le '1' ] && yum -y -q install sed grep gawk ethtool >/dev/null 2>&1
}

function acce_check()
{
  local IFS='.'
  read ver01 ver02 ver03 ver04 <<<"$1"
  sum01=$[$ver01*2**32]
  sum02=$[$ver02*2**16]
  sum03=$[$ver03*2**8]
  sum04=$[$ver04*2**0]
  sum=$[$sum01+$sum02+$sum03+$sum04]
  [ "$sum" -gt '12885627914' ] && echo "1" || echo "0"
}

function Install()
{
  Welcome;
  echo 'Preparatory work...'
  Uninstall;
  dep_check;

  # 检测系统信息
  [ -f /etc/redhat-release ] && KNA=$(awk '{print $1}' /etc/redhat-release)
  [ -f /etc/os-release ] && KNA=$(awk -F'[= "]' '/PRETTY_NAME/{print $3}' /etc/os-release)
  [ -f /etc/lsb-release ] && KNA=$(awk -F'[="]+' '/DISTRIB_ID/{print $2}' /etc/lsb-release)
  KNB=$(getconf LONG_BIT)
  echo "检测到系统: $KNA, 架构: x${KNB}, 内核: $KNK"

  [ ! -f /proc/net/dev ] && echo -ne "I can not find network device! \n\n" && exit 1;
  Eth_List=`cat /proc/net/dev |awk -F: 'function trim(str){sub(/^[ \t]*/,"",str); sub(/[ \t]*$/,"",str); return str } NR>2 {print trim($1)}'  |grep -Ev '^lo|^sit|^stf|^gif|^dummy|^vmnet|^vir|^gre|^ipip|^ppp|^bond|^tun|^tap|^ip6gre|^ip6tnl|^teql|^venet' |awk 'NR==1 {print $0}'`
  [ -z "$Eth_List" ] && echo "I can not find the server pubilc Ethernet! " && exit 1
  Eth=$(echo "$Eth_List" |head -n1)
  [ -z "$Eth" ] && Uninstall "Error! Not found a valid ether. "
  Mac=$(cat /sys/class/net/${Eth}/address)
  [ -z "$Mac" ] && Uninstall "Error! Not found mac code. "
  echo "网卡: $Eth, MAC: $Mac"

  # 1. 下载内核匹配表（自托管）
  echo "下载内核匹配表..."
  AcceData=$(wget --no-check-certificate -qO- "${SELF_HOST}/lotServer.log")
  if [ -z "$AcceData" ]; then
    echo "[错误] 无法获取内核匹配表! 请检查 ${SELF_HOST}/lotServer.log"
    exit 1
  fi

  AcceVer=$(echo "$AcceData" |grep "$KNA/" |grep "/x$KNB/" |grep "/$KNK/" |awk -F'/' '{print $NF}' |sort -nk 2 -t '_' |tail -n1)
  MyKernel=$(echo "$AcceData" |grep "$KNA/" |grep "/x$KNB/" |grep "/$KNK/" |grep "$AcceVer" |tail -n1)
  [ -z "$MyKernel" ] && echo -ne "内核不匹配! \n当前内核: $KNK \n请手动更换支持的内核后重试\n完整支持列表: ${SELF_HOST}/lotServer.log \n\n" && exit 1
  echo "匹配内核模块: $MyKernel"

  pause;
  KNN=$(echo "$MyKernel" |awk -F '/' '{ print $2 }') && [ -z "$KNN" ] && Uninstall "Error! Not Matched. "
  KNV=$(echo "$MyKernel" |awk -F '/' '{ print $5 }') && [ -z "$KNV" ] && Uninstall "Error! Not Matched. "
  AcceRoot="/tmp/lotServer"
  AcceTmp="${AcceRoot}/apxfiles"
  AcceBin="acce-"$KNV"-["$KNA"_"$KNN"_"$KNK"]"

  mkdir -p "${AcceTmp}/bin/"
  mkdir -p "${AcceTmp}/etc/"

  # 2. 下载内核模块 .ko 文件（自托管优先，GitHub 兜底）
  KO_SELF_URL="${SELF_HOST}/log/${MyKernel}"
  KO_GITHUB_URL="http://github.itzmx.com/1265578519/lotServer/main/${MyKernel}"

  echo "下载内核模块: ${AcceBin}"
  echo "  尝试: $KO_SELF_URL"
  wget --no-check-certificate -qO "${AcceTmp}/bin/${AcceBin}" "$KO_SELF_URL" 2>/dev/null
  if [ ! -f "${AcceTmp}/bin/${AcceBin}" ] || [ "$(du -b ${AcceTmp}/bin/${AcceBin} | cut -f1)" -lt 1000 ]; then
    echo "  自托管未命中，回落: $KO_GITHUB_URL"
    wget --no-check-certificate -qO "${AcceTmp}/bin/${AcceBin}" "$KO_GITHUB_URL" 2>/dev/null
  fi

  if [ ! -f "${AcceTmp}/bin/${AcceBin}" ] || [ "$(du -b ${AcceTmp}/bin/${AcceBin} | cut -f1)" -lt 1000 ]; then
    echo "[错误] 内核模块下载失败!"
    echo "  自托管: $KO_SELF_URL"
    echo "  GitHub: $KO_GITHUB_URL"
    Uninstall "Download Error! Not Found ${AcceBin}. "
  fi
  echo "内核模块下载成功 ($(du -h ${AcceTmp}/bin/${AcceBin} | cut -f1))"

  Welcome;

  # 3. 下载安装框架 tar（自托管）
  echo "下载安装框架..."
  wget --no-check-certificate -qO "/tmp/lotServer.tar" "${SELF_HOST}/lotServer.tar"
  tar -xvf "/tmp/lotServer.tar" -C /tmp

  # 4. License 生成（多 API 直连，一个不行换下一个）
  acce_ver=$(acce_check ${KNV})
  echo "生成 License..."
  LIC_OK=0
  declare -a KEYGEN_APIS=(
    "http://rs.91yun.pw/apx1.php?mac=${Mac}"
    "http://bbs.itzmx.com/1/keygen.php?ver=${acce_ver}&mac=${Mac}"
  )
  for api in "${KEYGEN_APIS[@]}"; do
    wget --no-check-certificate -qO "${AcceTmp}/etc/apx.lic" "$api" 2>/dev/null
    if [ -f "${AcceTmp}/etc/apx.lic" ] && [ "$(du -b ${AcceTmp}/etc/apx.lic |cut -f1)" -ge '152' ]; then
      LIC_OK=1
      echo "License 生成成功: $api"
      # 取 serial
      SNO=$(curl -s --connect-timeout 10 "http://rs.91yun.pw/apx1.php?mac=${Mac}&sno" 2>/dev/null)
      if [ -n "$SNO" ]; then
        sed -i "s/serial=\"sno\"/serial=\"$SNO\"/g" "${AcceTmp}/etc/config" 2>/dev/null
      fi
      break
    fi
  done
  if [ "$LIC_OK" -ne 1 ]; then
    echo "[错误] 所有 License API 均不可用!"
    echo "  尝试了:"
    for api in "${KEYGEN_APIS[@]}"; do echo "    - $api"; done
    Uninstall "Error! License generation failed. All keygen APIs are down."
  fi

  # 5. 配置并安装
  sed -i "s/^accif\=.*/accif\=\"$Eth\"/" "${AcceTmp}/etc/config"
  sed -i "s/^apxexe\=.*/apxexe\=\"\/appex\/bin\/$AcceBin\"/" "${AcceTmp}/etc/config"
  bash "${AcceRoot}/install.sh" -in 1000000 -out 1000000 -t 0 -r -b -i ${Eth}
  rm -rf /tmp/*lotServer* >/dev/null 2>&1

  Welcome;
  if [ -f /appex/bin/serverSpeeder.sh ]; then
    bash /appex/bin/serverSpeeder.sh status
  elif [ -f /appex/bin/lotServer.sh ]; then
    bash /appex/bin/lotServer.sh status
  fi
  exit 0
}

function Uninstall()
{
  AppexName="lotServer"
  [ -e /appex ] && chattr -R -i /appex >/dev/null 2>&1
  if [ -d /etc/rc.d ]; then
    rm -rf /etc/rc.d/init.d/serverSpeeder >/dev/null 2>&1
    rm -rf /etc/rc.d/rc*.d/*serverSpeeder >/dev/null 2>&1
    rm -rf /etc/rc.d/init.d/lotServer >/dev/null 2>&1
    rm -rf /etc/rc.d/rc*.d/*lotServer >/dev/null 2>&1
  fi
  if [ -d /etc/init.d ]; then
    rm -rf /etc/init.d/*serverSpeeder* >/dev/null 2>&1
    rm -rf /etc/rc*.d/*serverSpeeder* >/dev/null 2>&1
    rm -rf /etc/init.d/*lotServer* >/dev/null 2>&1
    rm -rf /etc/rc*.d/*lotServer* >/dev/null 2>&1
  fi
  rm -rf /etc/lotServer.conf >/dev/null 2>&1
  rm -rf /etc/serverSpeeder.conf >/dev/null 2>&1
  [ -f /appex/bin/lotServer.sh ] && AppexName="lotServer" && bash /appex/bin/lotServer.sh uninstall -f >/dev/null 2>&1
  [ -f /appex/bin/serverSpeeder.sh ] && AppexName="serverSpeeder" && bash /appex/bin/serverSpeeder.sh uninstall -f >/dev/null 2>&1
  rm -rf /appex >/dev/null 2>&1
  rm -rf /tmp/*${AppexName}* >/dev/null 2>&1
  [ -n "$1" ] && echo -ne "$AppexName has been removed! \n" && echo "$1" && echo -ne "\n\n\n" && exit 0
}

if [ $# == '1' ]; then
  [ "$1" == 'install' ] && KNK="$(uname -r)" && Install;
  [ "$1" == 'uninstall' ] && Welcome && pause && Uninstall "Done.";
elif [ $# == '2' ]; then
  [ "$1" == 'install' ] && KNK="$2" && Install;
else
  echo -ne "Usage:\n     bash $0 [install |uninstall |install '{Kernel Version}']\n"
fi
