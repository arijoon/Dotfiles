{
  runCommand,
  python3,
  bash,
  coreutils,
  shellcheck,
}:
runCommand "mouse-dpid"
  {
    nativeBuildInputs = [ shellcheck ];
    meta.mainProgram = "mouse-dpid-install";
  }
  ''
    install -Dm0444 ${./mouse-dpid.py} $out/libexec/mouse-dpid.py
    PYTHONPYCACHEPREFIX=$TMPDIR ${python3.interpreter} -m py_compile $out/libexec/mouse-dpid.py

    mkdir -p $out/lib/systemd/system $out/bin
    substitute ${./mouse-dpid.service} $out/lib/systemd/system/mouse-dpid.service \
      --subst-var out \
      --subst-var-by python ${python3.interpreter}

    substitute ${./install.sh} $out/bin/mouse-dpid-install \
      --subst-var out \
      --subst-var-by bash ${bash}/bin/bash \
      --subst-var-by coreutils ${coreutils}
    chmod 0555 $out/bin/mouse-dpid-install
    shellcheck $out/bin/mouse-dpid-install
  ''
