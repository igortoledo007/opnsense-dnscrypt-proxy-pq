<?php

// SPDX-License-Identifier: BSD-2-Clause
// Copyright (C) 2026 Igor Toledo

namespace OPNsense\DnscryptStatus;

class IndexController extends \OPNsense\Base\IndexController
{
    public function indexAction()
    {
        $this->view->pick('OPNsense/DnscryptStatus/index');
    }
}
