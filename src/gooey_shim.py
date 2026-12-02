import argparse


def Gooey(*args, **kwargs):
    def deco(fn):
        return fn
    return args[0] if args and callable(args[0]) else deco


def local_resource_path(p):
    return p


class GooeyParser(argparse.ArgumentParser):
    def _clean(self, kw):
        kw = dict(kw)
        kw.pop("widget", None)
        kw.pop("gooey_options", None)
        if kw.get("action") in (
            "store_true", "store_false", "store_const", "count", "help", "version"
        ):
            kw.pop("metavar", None)
        return kw

    def add_argument(self, *a, **kw):
        return super().add_argument(*a, **self._clean(kw))

    def _wrap_group(self, g):
        orig = g.add_argument
        g.add_argument = lambda *x, **y: orig(*x, **self._clean(y))
        orig_grp = g.add_argument_group
        g.add_argument_group = lambda *x, **y: self._wrap_group(
            orig_grp(*x, **{k: v for k, v in y.items() if k != "gooey_options"})
        )
        orig_mut = g.add_mutually_exclusive_group
        g.add_mutually_exclusive_group = lambda *x, **y: self._wrap_group(
            orig_mut(*x, **{k: v for k, v in y.items() if k != "gooey_options"})
        )
        return g

    def add_argument_group(self, *a, **kw):
        kw = {k: v for k, v in kw.items() if k != "gooey_options"}
        return self._wrap_group(super().add_argument_group(*a, **kw))

    def add_mutually_exclusive_group(self, *a, **kw):
        kw = {k: v for k, v in kw.items() if k != "gooey_options"}
        return self._wrap_group(super().add_mutually_exclusive_group(*a, **kw))
